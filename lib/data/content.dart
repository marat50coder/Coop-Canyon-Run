import 'package:flutter/material.dart';

/// Currency used to unlock a shop item.
enum Currency { coins, eggs }

/// A playable chicken skin. [index] maps to the sliced sprite pair
/// `chicken_stay_XX` / `chicken_run_XX`.
class ChickenSkin {
  const ChickenSkin({
    required this.index,
    required this.name,
    required this.price,
    this.currency = Currency.coins,
  });

  final int index;
  final String name;
  final int price;
  final Currency currency;

  String get stayAsset => 'chicken_stay_${index.toString().padLeft(2, '0')}';
  String get runAsset => 'chicken_run_${index.toString().padLeft(2, '0')}';
}

/// Order matches the sprite sheet (6 columns x 2 rows).
const List<ChickenSkin> kSkins = [
  ChickenSkin(index: 0, name: 'Classic Hen', price: 0),
  ChickenSkin(index: 1, name: 'Rusty Rooster', price: 800),
  ChickenSkin(index: 2, name: 'Midnight', price: 1200),
  ChickenSkin(index: 3, name: 'Golden Cluck', price: 2500),
  ChickenSkin(index: 4, name: 'Captain Beak', price: 6, currency: Currency.eggs),
  ChickenSkin(index: 5, name: 'Sir Feathers', price: 8, currency: Currency.eggs),
  ChickenSkin(index: 6, name: 'Explorer', price: 1800),
  ChickenSkin(index: 7, name: 'Farmer Joe', price: 1500),
  ChickenSkin(index: 8, name: 'Sheriff', price: 2200),
  ChickenSkin(index: 9, name: 'Super Chick', price: 10, currency: Currency.eggs),
  ChickenSkin(index: 10, name: 'Royal Hen', price: 12, currency: Currency.eggs),
  ChickenSkin(index: 11, name: 'Shadow Ninja', price: 15, currency: Currency.eggs),
];

/// A biome / location. [index] maps to `bg_locationN_asset`.
class GameLocation {
  const GameLocation({
    required this.index,
    required this.name,
    required this.price,
    required this.accent,
  });

  final int index; // 1..5
  final String name;
  final int price;
  final Color accent;

  String get bgAsset => 'bg_location$index';
}

const List<GameLocation> kLocations = [
  GameLocation(index: 1, name: 'Sunny Mesa', price: 0, accent: Color(0xFF4FC3F7)),
  GameLocation(index: 2, name: 'Amber Bluffs', price: 3000, accent: Color(0xFFFFB74D)),
  GameLocation(index: 3, name: 'Emerald Falls', price: 6000, accent: Color(0xFF66BB6A)),
  GameLocation(index: 4, name: 'Dusty Ridge', price: 9000, accent: Color(0xFFA1887F)),
  GameLocation(index: 5, name: 'Crimson Canyon', price: 12000, accent: Color(0xFFEF5350)),
];

/// The four ways to cross a gap.
enum CrossMethod { shortBridge, longBridge, trampoline, rope }

extension CrossMethodInfo on CrossMethod {
  String get label {
    switch (this) {
      case CrossMethod.shortBridge:
        return 'Short\nBridge';
      case CrossMethod.longBridge:
        return 'Long\nBridge';
      case CrossMethod.trampoline:
        return 'Trampoline';
      case CrossMethod.rope:
        return 'Rope';
    }
  }

  String get asset {
    switch (this) {
      case CrossMethod.shortBridge:
        return 'cross_short_bridge';
      case CrossMethod.longBridge:
        return 'cross_long_bridge';
      case CrossMethod.trampoline:
        return 'cross_trampoline';
      case CrossMethod.rope:
        return 'cross_rope_line';
    }
  }

  /// Location-specific sprite key (e.g. `cross_short_bridge_loc3`).
  String assetForLocation(int loc) => '${asset}_loc$loc';
}

/// Daily task definition.
enum TaskType { distance, coins, obstacles, trampoline, rope, eggs }

class DailyTaskDef {
  const DailyTaskDef(this.type, this.target, this.reward, this.description);
  final TaskType type;
  final int target;
  final int reward; // coins
  final String description;
}

const List<DailyTaskDef> kDailyTaskPool = [
  DailyTaskDef(TaskType.distance, 1500, 150, 'Run 1500 m in total'),
  DailyTaskDef(TaskType.distance, 3000, 300, 'Run 3000 m in total'),
  DailyTaskDef(TaskType.coins, 300, 150, 'Collect 300 coins'),
  DailyTaskDef(TaskType.coins, 500, 250, 'Collect 500 coins'),
  DailyTaskDef(TaskType.obstacles, 60, 200, 'Clear 60 gaps'),
  DailyTaskDef(TaskType.obstacles, 100, 350, 'Clear 100 gaps'),
  DailyTaskDef(TaskType.trampoline, 20, 150, 'Use the trampoline 20 times'),
  DailyTaskDef(TaskType.rope, 15, 150, 'Use the rope 15 times'),
  DailyTaskDef(TaskType.eggs, 3, 300, 'Collect 3 golden eggs'),
];

/// Achievement definition. Progress is derived from lifetime stats.
enum StatKey {
  bestDistance,
  totalDistance,
  coinsCollected,
  eggsCollected,
  obstaclesCleared,
  gamesPlayed,
  skinsUnlocked,
}

class Achievement {
  const Achievement(this.id, this.title, this.stat, this.target, this.reward);
  final String id;
  final String title;
  final StatKey stat;
  final int target;
  final int reward; // coins
}

const List<Achievement> kAchievements = [
  Achievement('run500', 'Getting Started', StatKey.bestDistance, 500, 200),
  Achievement('run2000', 'Canyon Sprinter', StatKey.bestDistance, 2000, 500),
  Achievement('run5000', 'Marathon Hen', StatKey.bestDistance, 5000, 1200),
  Achievement('dist20k', 'Long Hauler', StatKey.totalDistance, 20000, 800),
  Achievement('coins1k', 'Coin Hunter', StatKey.coinsCollected, 1000, 300),
  Achievement('coins10k', 'Coin Tycoon', StatKey.coinsCollected, 10000, 1500),
  Achievement('eggs10', 'Egg Collector', StatKey.eggsCollected, 10, 600),
  Achievement('eggs50', 'Golden Master', StatKey.eggsCollected, 50, 2000),
  Achievement('gaps200', 'Gap Buster', StatKey.obstaclesCleared, 200, 400),
  Achievement('gaps1000', 'Bridge Legend', StatKey.obstaclesCleared, 1000, 1800),
  Achievement('games25', 'Persistent', StatKey.gamesPlayed, 25, 300),
  Achievement('skins5', 'Fashion Fowl', StatKey.skinsUnlocked, 5, 700),
];
