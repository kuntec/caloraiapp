class NutritionInfo {
  final int calories, protein, carbs, fat;
  const NutritionInfo(this.calories, this.protein, this.carbs, this.fat);
}

class V3FoodItem {
  final String name, time, category;
  final NutritionInfo nutrition;
  const V3FoodItem(this.name, this.time, this.category, this.nutrition);
}
