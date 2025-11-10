import 'dart:io';
import 'package:gym_tracker/models/exercise.dart';
import 'package:gym_tracker/models/exercise_log.dart';
import 'package:gym_tracker/models/food.dart';
import 'package:gym_tracker/models/food_log.dart';
import 'package:gym_tracker/models/set_log.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, 'gym_tracker.db');
    return await openDatabase(
      path,
      version: 9, // <-- BUMP THE VERSION TO 7
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future _onCreate(Database db, int version) async {
    var batch = db.batch();
    batch.execute('''
      CREATE TABLE exercises (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE)
    ''');
    batch.execute('''
      CREATE TABLE exercise_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, exercise_id INTEGER NOT NULL, FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE CASCADE)
    ''');
    batch.execute('''
      CREATE TABLE sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_log_id INTEGER NOT NULL,
        reps INTEGER NOT NULL,
        weight REAL, -- <-- THE CRITICAL FIX: 'NOT NULL' IS REMOVED
        FOREIGN KEY (exercise_log_id) REFERENCES exercise_logs (id) ON DELETE CASCADE
      )
    ''');
    batch.execute('''
      CREATE TABLE measurements (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, weight REAL, height REAL, neck REAL, shoulders REAL, wrist REAL, biceps REAL, forearms REAL, chest REAL, waist REAL, hips REAL, thighs REAL, calves REAL, bmi REAL, body_fat_percentage REAL, out_seam REAL, in_seam REAL, shoe_size REAL)
    ''');
    batch.execute('''
      CREATE TABLE foods (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, calories REAL NOT NULL, protein REAL NOT NULL, carbs REAL, fats REAL)
    ''');
    batch.execute('''
      CREATE TABLE food_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, food_id INTEGER NOT NULL, date TEXT NOT NULL, meal TEXT NOT NULL, servings REAL NOT NULL, FOREIGN KEY (food_id) REFERENCES foods (id) ON DELETE CASCADE)
    ''');
    batch.execute('''
      CREATE TABLE meal_plan_items (id INTEGER PRIMARY KEY AUTOINCREMENT, meal TEXT NOT NULL, food_name TEXT NOT NULL, servings REAL NOT NULL, calories REAL NOT NULL, protein REAL NOT NULL)
    ''');
    batch.execute('''
      CREATE TABLE progress_photos (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, image_path TEXT NOT NULL)
    ''');
    batch.execute('''
      CREATE TABLE supplements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        total_servings REAL NOT NULL,
        servings_remaining REAL NOT NULL,
        calories_per_serving REAL NOT NULL,
        protein_per_serving REAL NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE water_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        amount_ml INTEGER NOT NULL
      )
    ''');
    await batch.commit();
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // This robust strategy will wipe and rebuild the database on any version change.
    // It's the safest approach during development to avoid migration errors.
    await _dropAllTables(db);
    await _onCreate(db, newVersion);
  }

  Future<void> _dropAllTables(Database db) async {
    var batch = db.batch();
    batch.execute('DROP TABLE IF EXISTS progress_photos');
    batch.execute('DROP TABLE IF EXISTS meal_plan_items');
    batch.execute('DROP TABLE IF EXISTS food_logs');
    batch.execute('DROP TABLE IF EXISTS foods');
    batch.execute('DROP TABLE IF EXISTS measurements');
    batch.execute('DROP TABLE IF EXISTS sets');
    batch.execute('DROP TABLE IF EXISTS exercise_logs');
    batch.execute('DROP TABLE IF EXISTS exercises');
    batch.execute('DROP TABLE IF EXISTS supplements');
    batch.execute('DROP TABLE IF EXISTS water_logs'); 
    await batch.commit();
  }

// --- WORKOUT FUNCTIONS ---

  Future<List<Exercise>> getAllExercises() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('exercises', orderBy: 'name ASC');
    return List.generate(maps.length, (i) => Exercise.fromMap(maps[i]));
  }

  Future<Exercise> getOrCreateExercise(String name) async {
    final db = await database;
    final standardizedName = name.trim().toLowerCase();
    
    List<Map<String, dynamic>> maps = await db.query(
      'exercises', where: 'LOWER(name) = ?', whereArgs: [standardizedName]);

    if (maps.isNotEmpty) {
      return Exercise.fromMap(maps.first);
    } else {
      final newId = await db.insert('exercises', {'name': name.trim()},
          conflictAlgorithm: ConflictAlgorithm.ignore);
      return Exercise(id: newId, name: name.trim());
    }
  }

  Future<void> addExerciseLog(ExerciseLog exerciseLog) async {
    final db = await database;
    await db.transaction((txn) async {
      int exerciseLogId = await txn.insert('exercise_logs', {
        'date': exerciseLog.date.toIso8601String(),
        'exercise_id': exerciseLog.exercise.id,
      });
      for (var set in exerciseLog.sets) {
        var setData = set.toMap();
        setData['exercise_log_id'] = exerciseLogId;
        await txn.insert('sets', setData);
      }
    });
  }

  Future<List<ExerciseLog>> getExerciseLogsForDate(DateTime date) async {
    final db = await database;
    String formattedDate = DateFormat('yyyy-MM-dd').format(date);
    final List<Map<String, dynamic>> logMaps = await db.rawQuery('''
      SELECT el.id as log_id, el.date, e.id as exercise_id, e.name
      FROM exercise_logs el
      JOIN exercises e ON el.exercise_id = e.id
      WHERE date(el.date) = ?
    ''', [formattedDate]);
    
    List<ExerciseLog> exerciseLogs = [];
    for (var logMap in logMaps) {
      final List<Map<String, dynamic>> setMaps = await db.query(
        'sets', where: 'exercise_log_id = ?', whereArgs: [logMap['log_id']]);
      List<SetLog> sets = setMaps.map((setMap) => SetLog.fromMap(setMap)).toList();
      Exercise exercise = Exercise(id: logMap['exercise_id'], name: logMap['name']);
      exerciseLogs.add(ExerciseLog(
        id: logMap['log_id'],
        date: DateTime.parse(logMap['date']),
        exercise: exercise,
        sets: sets,
      ));
    }
    return exerciseLogs;
  }
  
  Future<List<DateTime>> getDatesWithWorkouts() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'exercise_logs', distinct: true, columns: ['date']);
    return List.generate(maps.length, (i) => DateTime.parse(maps[i]['date']));
  }
  
  Future<void> deleteExerciseLog(int logId) async {
    final db = await database;
    await db.delete('exercise_logs', where: 'id = ?', whereArgs: [logId]);
  }

  Future<List<ExerciseLog>> getLogsForExercise(int exerciseId) async {
    final db = await database;
    final List<Map<String, dynamic>> logMaps = await db.rawQuery('''
      SELECT el.id as log_id, el.date, e.id as exercise_id, e.name
      FROM exercise_logs el
      JOIN exercises e ON el.exercise_id = e.id
      WHERE el.exercise_id = ?
      ORDER BY el.date ASC
    ''', [exerciseId]);

    List<ExerciseLog> exerciseLogs = [];
    for (var logMap in logMaps) {
      final List<Map<String, dynamic>> setMaps = await db.query(
        'sets', where: 'exercise_log_id = ?', whereArgs: [logMap['log_id']]);
      List<SetLog> sets = setMaps.map((setMap) => SetLog.fromMap(setMap)).toList();
      Exercise exercise = Exercise(id: logMap['exercise_id'], name: logMap['name']);
      exerciseLogs.add(ExerciseLog(
        id: logMap['log_id'],
        date: DateTime.parse(logMap['date']),
        exercise: exercise,
        sets: sets,
      ));
    }
    return exerciseLogs;
  }
  
  Future<double> getHeaviestWeightForExercise(int exerciseId) async {
    final db = await database;
    final List<Map<String, dynamic>> result = await db.rawQuery('''
      SELECT MAX(s.weight) as max_weight
      FROM sets s
      JOIN exercise_logs el ON s.exercise_log_id = el.id
      WHERE el.exercise_id = ?
    ''', [exerciseId]);
    if (result.isNotEmpty && result.first['max_weight'] != null) {
      return result.first['max_weight'] as double;
    }
    return 0.0;
  }
  // --- MEASUREMENT FUNCTIONS ---

  Future<void> addOrUpdateMeasurement(Map<String, dynamic> measurement) async {
    final db = await database;
    String date = measurement['date'];
    final List<Map<String, dynamic>> existing = await db.query(
      'measurements', where: 'date(date) = ?', whereArgs: [date]);
    if (existing.isNotEmpty) {
      await db.update('measurements', measurement, where: 'id = ?', whereArgs: [existing.first['id']]);
    } else {
      await db.insert('measurements', measurement);
    }
  }

  Future<List<Map<String, dynamic>>> getMeasurementsHistory() async {
    final db = await database;
    return db.query('measurements', orderBy: 'date DESC');
  }

  Future<Map<String, dynamic>> getLatestMeasurements() async {
    final db = await database;
    final columns = [
        'weight', 'height', 'neck', 'shoulders', 'wrist', 'biceps', 'forearms', 'chest',
        'waist', 'hips', 'thighs', 'calves', 'bmi', 'body_fat_percentage', 'out_seam',
        'in_seam', 'shoe_size'
    ];
    final latestMeasurements = <String, dynamic>{};
    for (String column in columns) {
        final List<Map<String, dynamic>> result = await db.query(
        'measurements',
        columns: [column, 'date'],
        where: '$column IS NOT NULL',
        orderBy: 'date DESC',
        limit: 1,
        );
        if (result.isNotEmpty) {
        latestMeasurements[column] = result.first;
        }
    }
    return latestMeasurements;
  }
  
  Future<void> deleteMeasurement(int id) async {
    final db = await database;
    await db.delete('measurements', where: 'id = ?', whereArgs: [id]);
  }

  // --- NUTRITION FUNCTIONS ---

  Future<List<Food>> getAllFoods() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('foods', orderBy: 'name ASC');
    return List.generate(maps.length, (i) => Food.fromMap(maps[i]));
  }

  Future<Food> getOrCreateFood(Food food) async {
    final db = await database;
    final standardizedName = food.name.trim().toLowerCase();
    
    List<Map<String, dynamic>> maps = await db.query(
      'foods', where: 'LOWER(name) = ?', whereArgs: [standardizedName]);

    if (maps.isNotEmpty) {
      return Food.fromMap(maps.first);
    } else {
      final newId = await db.insert('foods', food.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      return Food(
        id: newId, name: food.name.trim(), calories: food.calories, protein: food.protein,
        carbs: food.carbs, fats: food.fats,
      );
    }
  }

  Future<void> addFoodLog(int foodId, DateTime date, String meal, double servings) async {
    final db = await database;
    await db.insert('food_logs', {
      'food_id': foodId,
      'date': DateFormat('yyyy-MM-dd').format(date),
      'meal': meal,
      'servings': servings,
    });
  }

  Future<List<FoodLog>> getFoodLogsForDate(DateTime date) async {
    final db = await database;
    String formattedDate = DateFormat('yyyy-MM-dd').format(date);

    final List<Map<String, dynamic>> logMaps = await db.rawQuery('''
      SELECT fl.id as log_id, fl.date, fl.meal, fl.servings,
             f.id as food_id, f.name, f.calories, f.protein, f.carbs, f.fats
      FROM food_logs fl
      JOIN foods f ON fl.food_id = f.id
      WHERE date(fl.date) = ?
    ''', [formattedDate]);
    
    List<FoodLog> foodLogs = [];
    for (var map in logMaps) {
      final food = Food(
        id: map['food_id'], name: map['name'], calories: map['calories'],
        protein: map['protein'], carbs: map['carbs'], fats: map['fats'],
      );
      foodLogs.add(FoodLog(
        id: map['log_id'], food: food, date: DateTime.parse(map['date']),
        meal: map['meal'], servings: map['servings'],
      ));
    }
    return foodLogs;
  }

  Future<void> deleteFoodLog(int logId) async {
    final db = await database;
    await db.delete('food_logs', where: 'id = ?', whereArgs: [logId]);
  }
  
  // --- MEAL PLAN FUNCTIONS ---

  Future<void> addMealPlanItem(String meal, String foodName, double servings, double calories, double protein) async {
    final db = await database;
    await db.insert('meal_plan_items', {
      'meal': meal,
      'food_name': foodName,
      'servings': servings,
      'calories': calories,
      'protein': protein,
    });
  }

  Future<Map<String, List<Map<String, dynamic>>>> getMealPlan() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('meal_plan_items');
    
    final Map<String, List<Map<String, dynamic>>> plan = {
      'Breakfast': [],
      'Pre-Workout Meal': [],
      'Post-Workout Meal': [],
      'Lunch': [],
      'Dinner': [],
    };
    
    for (var item in maps) {
      if (plan.containsKey(item['meal'])) {
        plan[item['meal']]!.add(item);
      }
    }
    return plan;
  }

  Future<void> deleteMealPlanItem(int id) async {
    final db = await database;
    await db.delete('meal_plan_items', where: 'id = ?', whereArgs: [id]);
  }

  // --- GENERAL DATABASE MANAGEMENT ---

  Future<void> wipeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
    
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, 'gym_tracker.db');
    await deleteDatabase(path);
  }
  
    Future<void> addProgressPhoto(String path, DateTime date) async {
    final db = await database;
    await db.insert('progress_photos', {
      'image_path': path,
      'date': DateFormat('yyyy-MM-dd').format(date),
    });
  }

  Future<List<Map<String, dynamic>>> getProgressPhotos() async {
    final db = await database;
    return db.query('progress_photos', orderBy: 'date DESC');
  }

  Future<void> deleteProgressPhoto(int id) async {
    final db = await database;
    await db.delete('progress_photos', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addSupplement(Map<String, dynamic> supplementData) async {
    final db = await database;
    await db.insert('supplements', supplementData);
  }

  /// Fetches all current supplements.
  Future<List<Map<String, dynamic>>> getSupplements() async {
    final db = await database;
    return db.query('supplements', orderBy: 'name ASC');
  }

  /// Updates a supplement's remaining servings.
  Future<void> updateSupplementServings(int id, double remaining) async {
    final db = await database;
    await db.update(
      'supplements',
      {'servings_remaining': remaining},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a supplement.
  Future<void> deleteSupplement(int id) async {
    final db = await database;
    await db.delete('supplements', where: 'id = ?', whereArgs: [id]);
  }

  /// Adds a water log entry for a specific date.
  Future<void> addWaterLog(DateTime date, int amountMl) async {
    final db = await database;
    await db.insert('water_logs', {
      'date': DateFormat('yyyy-MM-dd').format(date),
      'amount_ml': amountMl,
    });
  }

  /// Gets the total water intake for a specific date.
  Future<int> getTotalWaterForDate(DateTime date) async {
    final db = await database;
    String formattedDate = DateFormat('yyyy-MM-dd').format(date);
    
    final result = await db.rawQuery(
      'SELECT SUM(amount_ml) as total FROM water_logs WHERE date(date) = ?',
      [formattedDate]
    );

    if (result.isNotEmpty && result.first['total'] != null) {
      return result.first['total'] as int;
    }
    return 0;
  }

  Future<Map<String, dynamic>?> getFirstWeightEntry() async {
  final db = await database;
  final List<Map<String, dynamic>> maps = await db.query(
    'measurements',
    where: 'weight IS NOT NULL',
    orderBy: 'date ASC', // Order by date ascending to get the oldest
    limit: 1,
  );
  if (maps.isNotEmpty) {
    return maps.first;
  }
  return null;
}
}