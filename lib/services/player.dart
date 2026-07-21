import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/content.dart';

/// Central player profile: currencies, progression and settings.
/// Persists everything to [SharedPreferences] and notifies listeners on change.
class Player extends ChangeNotifier {
  Player._();
  static final Player instance = Player._();

  late SharedPreferences _prefs;
  bool _ready = false;
  bool get isReady => _ready;

  // Currencies & stats
  int coins = 0;
  int eggs = 0;
  int bestDistance = 0;
  int totalDistance = 0;
  int gamesPlayed = 0;
  int obstaclesCleared = 0;
  int coinsCollected = 0;
  int eggsCollected = 0;

  // Progression
  Set<int> unlockedSkins = {0};
  int selectedSkin = 0;
  Set<int> unlockedLocations = {1};
  int selectedLocation = 1;
  Set<String> claimedAchievements = {};

  // Settings
  bool soundOn = true;
  bool musicOn = true;

  // Daily systems (stored as epoch-day strings)
  int dailyDropDay = 0;
  int dailyDropStreak = 0;
  int spinDay = 0;

  // Daily tasks
  int tasksDay = 0;
  List<int> taskDefs = []; // indices into kDailyTaskPool
  List<int> taskProgress = [];
  List<bool> taskClaimed = [];

  final Random _rng = Random();

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _load();
    _ensureDailyTasks();
    _ready = true;
  }

  int get _today => DateTime.now().difference(DateTime(2020)).inDays;

  void _load() {
    coins = _prefs.getInt('coins') ?? 0;
    eggs = _prefs.getInt('eggs') ?? 0;
    bestDistance = _prefs.getInt('bestDistance') ?? 0;
    totalDistance = _prefs.getInt('totalDistance') ?? 0;
    gamesPlayed = _prefs.getInt('gamesPlayed') ?? 0;
    obstaclesCleared = _prefs.getInt('obstaclesCleared') ?? 0;
    coinsCollected = _prefs.getInt('coinsCollected') ?? 0;
    eggsCollected = _prefs.getInt('eggsCollected') ?? 0;

    unlockedSkins = _readIntSet('unlockedSkins', {0});
    selectedSkin = _prefs.getInt('selectedSkin') ?? 0;
    unlockedLocations = _readIntSet('unlockedLocations', {1});
    selectedLocation = _prefs.getInt('selectedLocation') ?? 1;
    claimedAchievements =
        (_prefs.getStringList('claimedAchievements') ?? const []).toSet();

    soundOn = _prefs.getBool('soundOn') ?? true;
    musicOn = _prefs.getBool('musicOn') ?? true;

    dailyDropDay = _prefs.getInt('dailyDropDay') ?? 0;
    dailyDropStreak = _prefs.getInt('dailyDropStreak') ?? 0;
    spinDay = _prefs.getInt('spinDay') ?? 0;

    tasksDay = _prefs.getInt('tasksDay') ?? 0;
    taskDefs = _readIntList('taskDefs');
    taskProgress = _readIntList('taskProgress');
    taskClaimed = (_prefs.getStringList('taskClaimed') ?? const [])
        .map((e) => e == '1')
        .toList();
  }

  Set<int> _readIntSet(String key, Set<int> fallback) {
    final list = _prefs.getStringList(key);
    if (list == null) return {...fallback};
    return list.map(int.parse).toSet();
  }

  List<int> _readIntList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List).map((e) => e as int).toList();
  }

  Future<void> _save() async {
    await _prefs.setInt('coins', coins);
    await _prefs.setInt('eggs', eggs);
    await _prefs.setInt('bestDistance', bestDistance);
    await _prefs.setInt('totalDistance', totalDistance);
    await _prefs.setInt('gamesPlayed', gamesPlayed);
    await _prefs.setInt('obstaclesCleared', obstaclesCleared);
    await _prefs.setInt('coinsCollected', coinsCollected);
    await _prefs.setInt('eggsCollected', eggsCollected);
    await _prefs.setStringList(
        'unlockedSkins', unlockedSkins.map((e) => '$e').toList());
    await _prefs.setInt('selectedSkin', selectedSkin);
    await _prefs.setStringList(
        'unlockedLocations', unlockedLocations.map((e) => '$e').toList());
    await _prefs.setInt('selectedLocation', selectedLocation);
    await _prefs.setStringList(
        'claimedAchievements', claimedAchievements.toList());
    await _prefs.setBool('soundOn', soundOn);
    await _prefs.setBool('musicOn', musicOn);
    await _prefs.setInt('dailyDropDay', dailyDropDay);
    await _prefs.setInt('dailyDropStreak', dailyDropStreak);
    await _prefs.setInt('spinDay', spinDay);
    await _prefs.setInt('tasksDay', tasksDay);
    await _prefs.setString('taskDefs', jsonEncode(taskDefs));
    await _prefs.setString('taskProgress', jsonEncode(taskProgress));
    await _prefs.setStringList(
        'taskClaimed', taskClaimed.map((e) => e ? '1' : '0').toList());
  }

  void _commit() {
    notifyListeners();
    _save();
  }

  // ---- Currency ----
  void addCoins(int n) {
    coins += n;
    if (n > 0) coinsCollected += n;
    _commit();
  }

  bool spendCoins(int n) {
    if (coins < n) return false;
    coins -= n;
    _commit();
    return true;
  }

  void addEggs(int n) {
    eggs += n;
    if (n > 0) eggsCollected += n;
    _commit();
  }

  bool spendEggs(int n) {
    if (eggs < n) return false;
    eggs -= n;
    _commit();
    return true;
  }

  // ---- Shop ----
  bool buySkin(ChickenSkin skin) {
    if (unlockedSkins.contains(skin.index)) return true;
    final ok = skin.currency == Currency.coins
        ? spendCoins(skin.price)
        : spendEggs(skin.price);
    if (!ok) return false;
    unlockedSkins.add(skin.index);
    selectedSkin = skin.index;
    _commit();
    return true;
  }

  void selectSkin(int index) {
    if (!unlockedSkins.contains(index)) return;
    selectedSkin = index;
    _commit();
  }

  bool buyLocation(GameLocation loc) {
    if (unlockedLocations.contains(loc.index)) return true;
    if (!spendCoins(loc.price)) return false;
    unlockedLocations.add(loc.index);
    selectedLocation = loc.index;
    _commit();
    return true;
  }

  void selectLocation(int index) {
    if (!unlockedLocations.contains(index)) return;
    selectedLocation = index;
    _commit();
  }

  // ---- Settings ----
  void setSound(bool v) {
    soundOn = v;
    _commit();
  }

  void setMusic(bool v) {
    musicOn = v;
    _commit();
  }

  // ---- Run results ----
  /// Called at the end of a run. Returns true if a new record was set.
  bool recordRun({
    required int distance,
    required int coinsThisRun,
    required int eggsThisRun,
    required int obstacles,
    required int trampolineUses,
    required int ropeUses,
  }) {
    final isRecord = distance > bestDistance;
    if (isRecord) bestDistance = distance;
    totalDistance += distance;
    gamesPlayed += 1;
    obstaclesCleared += obstacles;
    coins += coinsThisRun;
    coinsCollected += coinsThisRun;
    eggs += eggsThisRun;
    eggsCollected += eggsThisRun;
    _advanceTasks(TaskType.distance, distance);
    _advanceTasks(TaskType.obstacles, obstacles);
    _advanceTasks(TaskType.trampoline, trampolineUses);
    _advanceTasks(TaskType.rope, ropeUses);
    _advanceTasks(TaskType.coins, coinsThisRun);
    _advanceTasks(TaskType.eggs, eggsThisRun);
    _commit();
    return isRecord;
  }

  // ---- Daily Drop ----
  bool get dailyDropAvailable => dailyDropDay != _today;

  int claimDailyDrop() {
    if (!dailyDropAvailable) return 0;
    // streak resets if a day was missed
    if (dailyDropDay == _today - 1) {
      dailyDropStreak += 1;
    } else {
      dailyDropStreak = 1;
    }
    dailyDropDay = _today;
    final reward = 100 + (dailyDropStreak.clamp(1, 7) - 1) * 75;
    coins += reward;
    coinsCollected += reward;
    if (dailyDropStreak % 7 == 0) eggs += 1;
    _commit();
    return reward;
  }

  // ---- Daily Spin ----
  bool get spinAvailable => spinDay != _today;

  void markSpun() {
    spinDay = _today;
    _commit();
  }

  // ---- Daily Tasks ----
  void _ensureDailyTasks() {
    if (tasksDay == _today && taskDefs.length == 3) return;
    tasksDay = _today;
    final indices = List<int>.generate(kDailyTaskPool.length, (i) => i)
      ..shuffle(_rng);
    taskDefs = indices.take(3).toList();
    taskProgress = [0, 0, 0];
    taskClaimed = [false, false, false];
    _save();
  }

  void reloadTasksIfNewDay() {
    if (tasksDay != _today) {
      _ensureDailyTasks();
      notifyListeners();
    }
  }

  void _advanceTasks(TaskType type, int amount) {
    if (amount <= 0) return;
    for (var i = 0; i < taskDefs.length; i++) {
      final def = kDailyTaskPool[taskDefs[i]];
      if (def.type == type) {
        taskProgress[i] += amount;
      }
    }
  }

  /// Live task advance for coins/eggs during a run.
  void advanceTask(TaskType type, int amount) {
    _advanceTasks(type, amount);
  }

  bool taskComplete(int i) =>
      taskProgress[i] >= kDailyTaskPool[taskDefs[i]].target;

  int claimTask(int i) {
    if (!taskComplete(i) || taskClaimed[i]) return 0;
    taskClaimed[i] = true;
    final reward = kDailyTaskPool[taskDefs[i]].reward;
    coins += reward;
    coinsCollected += reward;
    _commit();
    return reward;
  }

  // ---- Achievements ----
  int statValue(StatKey key) {
    switch (key) {
      case StatKey.bestDistance:
        return bestDistance;
      case StatKey.totalDistance:
        return totalDistance;
      case StatKey.coinsCollected:
        return coinsCollected;
      case StatKey.eggsCollected:
        return eggsCollected;
      case StatKey.obstaclesCleared:
        return obstaclesCleared;
      case StatKey.gamesPlayed:
        return gamesPlayed;
      case StatKey.skinsUnlocked:
        return unlockedSkins.length;
    }
  }

  bool achievementDone(Achievement a) => statValue(a.stat) >= a.target;

  // ---- Reset ----
  Future<void> resetAll() async {
    await _prefs.clear();
    coins = 0;
    eggs = 0;
    bestDistance = 0;
    totalDistance = 0;
    gamesPlayed = 0;
    obstaclesCleared = 0;
    coinsCollected = 0;
    eggsCollected = 0;
    unlockedSkins = {0};
    selectedSkin = 0;
    unlockedLocations = {1};
    selectedLocation = 1;
    claimedAchievements = {};
    soundOn = true;
    musicOn = true;
    dailyDropDay = 0;
    dailyDropStreak = 0;
    spinDay = 0;
    tasksDay = 0;
    _ensureDailyTasks();
    _commit();
  }

  int claimAchievement(Achievement a) {
    if (!achievementDone(a) || claimedAchievements.contains(a.id)) return 0;
    claimedAchievements.add(a.id);
    coins += a.reward;
    coinsCollected += a.reward;
    _commit();
    return a.reward;
  }
}
