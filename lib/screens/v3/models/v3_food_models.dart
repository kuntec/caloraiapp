// V3 Food Module — shared data models
// All screens in lib/screens/v3/food/ import from here.

// ─────────────────────────────────────────────────────────────────────────────
// Ingredient
// ─────────────────────────────────────────────────────────────────────────────
class V3Ingredient {
  final String id;
  final String name;
  final String imageUrl;
  final String category;
  final double caloriesPer100g;
  final double proteinG;
  final double carbsG;
  final double fatsG;

  const V3Ingredient({
    required this.id,
    required this.name,
    this.imageUrl = '',
    this.category = 'other',
    required this.caloriesPer100g,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
  });

  factory V3Ingredient.fromJson(Map<String, dynamic> j) => V3Ingredient(
        id:              j['_id'] ?? '',
        name:            j['name'] ?? '',
        imageUrl:        j['imageUrl'] ?? '',
        category:        j['category'] ?? 'other',
        caloriesPer100g: (j['caloriesPer100g'] ?? 0).toDouble(),
        proteinG:        (j['protein_g'] ?? 0).toDouble(),
        carbsG:          (j['carbs_g'] ?? 0).toDouble(),
        fatsG:           (j['fats_g'] ?? 0).toDouble(),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Selected ingredient (with quantity)
// ─────────────────────────────────────────────────────────────────────────────
class SelectedIngredient {
  final V3Ingredient ingredient;
  double quantityG;

  SelectedIngredient({required this.ingredient, this.quantityG = 100});

  double get calories => ingredient.caloriesPer100g * quantityG / 100;
  double get protein  => ingredient.proteinG        * quantityG / 100;
  double get carbs    => ingredient.carbsG           * quantityG / 100;
  double get fats     => ingredient.fatsG            * quantityG / 100;
}

// ─────────────────────────────────────────────────────────────────────────────
// Restaurant
// ─────────────────────────────────────────────────────────────────────────────
class V3Restaurant {
  final String id;
  final String name;
  final String slug;
  final String logo;
  final String coverImage;
  final String category;
  final String description;
  final bool isActive;

  const V3Restaurant({
    required this.id,
    required this.name,
    this.slug = '',
    this.logo = '',
    this.coverImage = '',
    this.category = '',
    this.description = '',
    this.isActive = true,
  });

  factory V3Restaurant.fromJson(Map<String, dynamic> j) => V3Restaurant(
        id:          j['_id'] ?? '',
        name:        j['name'] ?? '',
        slug:        j['slug'] ?? '',
        logo:        j['logo'] ?? '',
        coverImage:  j['coverImage'] ?? '',
        category:    j['category'] ?? '',
        description: j['description'] ?? '',
        isActive:    j['isActive'] ?? true,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// MenuItem portion
// ─────────────────────────────────────────────────────────────────────────────
class V3Portion {
  final String label;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;

  const V3Portion({
    required this.label,
    required this.calories,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
  });

  factory V3Portion.fromJson(Map<String, dynamic> j) => V3Portion(
        label:    j['label'] ?? 'Regular',
        calories: (j['calories'] ?? 0).toInt(),
        // DB uses camelCase (proteinG); fallback to snake_case for older data
        proteinG: (j['proteinG'] ?? j['protein_g'] ?? 0).toDouble(),
        carbsG:   (j['carbsG']   ?? j['carbs_g']   ?? 0).toDouble(),
        fatsG:    (j['fatsG']    ?? j['fats_g']    ?? 0).toDouble(),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// MenuItem
// ─────────────────────────────────────────────────────────────────────────────
class V3MenuItem {
  final String id;
  final String name;
  final String description;
  final String image;
  final String categoryName;
  final List<V3Portion> portions;
  final List<String> tags;
  final bool isActive;

  const V3MenuItem({
    required this.id,
    required this.name,
    this.description = '',
    this.image = '',
    this.categoryName = '',
    this.portions = const [],
    this.tags = const [],
    this.isActive = true,
  });

  factory V3MenuItem.fromJson(Map<String, dynamic> j) => V3MenuItem(
        id:           j['_id'] ?? '',
        name:         j['name'] ?? '',
        description:  j['description'] ?? '',
        image:        j['image'] ?? '',
        categoryName: j['categoryName'] ?? '',
        portions:     (j['portions'] as List? ?? [])
            .map((p) => V3Portion.fromJson(p as Map<String, dynamic>))
            .toList(),
        tags:    List<String>.from(j['tags'] ?? []),
        isActive: j['isActive'] ?? true,
      );

  int get defaultCalories => portions.isNotEmpty ? portions.first.calories : 0;
}

// ─────────────────────────────────────────────────────────────────────────────
// FoodLog entry (from API response)
// ─────────────────────────────────────────────────────────────────────────────
class V3FoodLog {
  final String id;
  final String foodId;
  final String foodName;
  final String imageUrl;
  final String mealType;
  final double servings;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String source;

  const V3FoodLog({
    required this.id,
    required this.foodId,
    required this.foodName,
    this.imageUrl = '',
    required this.mealType,
    this.servings = 1,
    required this.calories,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
    this.source = 'manual',
  });

  factory V3FoodLog.fromJson(Map<String, dynamic> j) {
    final n = j['nutrients'] as Map<String, dynamic>? ?? {};
    return V3FoodLog(
      id:        j['_id'] ?? '',
      foodId:    j['foodId'] ?? '',
      foodName:  j['foodNameSnapshot'] ?? '',
      imageUrl:  j['imageUrl'] ?? '',
      mealType:  j['mealType'] ?? 'snack',
      servings:  (j['servings'] ?? 1).toDouble(),
      calories:  (n['calories'] ?? 0).toInt(),
      proteinG:  (n['protein_g'] ?? 0).toDouble(),
      carbsG:    (n['carbs_g'] ?? 0).toDouble(),
      fatsG:     (n['fats_g'] ?? 0).toDouble(),
      source:    j['source'] ?? 'manual',
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Food search result
// ─────────────────────────────────────────────────────────────────────────────
class V3Food {
  final String id;
  final String name;
  final String brand;
  final String imageUrl;
  final String source;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final double servingSize;
  final String servingUnit;

  const V3Food({
    required this.id,
    required this.name,
    this.brand = '',
    this.imageUrl = '',
    this.source = 'user',
    required this.calories,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
    this.servingSize = 1,
    this.servingUnit = 'serving',
  });

  factory V3Food.fromJson(Map<String, dynamic> j) {
    final n = j['nutrients'] as Map<String, dynamic>? ?? {};
    return V3Food(
      id:          j['_id'] ?? '',
      name:        j['name'] ?? '',
      brand:       j['brand'] ?? '',
      imageUrl:    j['imageUrl'] ?? '',
      source:      j['source'] ?? 'user',
      calories:    (n['calories'] ?? 0).toInt(),
      proteinG:    (n['protein_g'] ?? 0).toDouble(),
      carbsG:      (n['carbs_g'] ?? 0).toDouble(),
      fatsG:       (n['fats_g'] ?? 0).toDouble(),
      servingSize: (j['servingSize'] ?? 1).toDouble(),
      servingUnit: j['servingUnit'] ?? 'serving',
    );
  }
}
