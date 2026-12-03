import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('nl'),
    Locale('ru')
  ];

  /// App name
  ///
  /// In en, this message translates to:
  /// **'Calor AI'**
  String get appTitle;

  /// No description provided for @stayOnTrack.
  ///
  /// In en, this message translates to:
  /// **'Stay on track for your nutrition goals!'**
  String get stayOnTrack;

  /// No description provided for @weeklyProgress.
  ///
  /// In en, this message translates to:
  /// **'Weekly Progress'**
  String get weeklyProgress;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get viewAll;

  /// No description provided for @recentlyLogged.
  ///
  /// In en, this message translates to:
  /// **'Recently Logged'**
  String get recentlyLogged;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll;

  /// No description provided for @noMealsLogged.
  ///
  /// In en, this message translates to:
  /// **'No meals logged for this day.'**
  String get noMealsLogged;

  /// No description provided for @weeklyChartComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Weekly chart coming soon'**
  String get weeklyChartComingSoon;

  /// No description provided for @yourMealPlan.
  ///
  /// In en, this message translates to:
  /// **'Your Meal Plan'**
  String get yourMealPlan;

  /// No description provided for @personalizedForYourGoals.
  ///
  /// In en, this message translates to:
  /// **'Personalized for your goals'**
  String get personalizedForYourGoals;

  /// No description provided for @viewPlan.
  ///
  /// In en, this message translates to:
  /// **'View Plan'**
  String get viewPlan;

  /// No description provided for @aiPowered.
  ///
  /// In en, this message translates to:
  /// **'AI POWERED'**
  String get aiPowered;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @challenges.
  ///
  /// In en, this message translates to:
  /// **'Challenges'**
  String get challenges;

  /// No description provided for @todaysProgress.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Progress'**
  String get todaysProgress;

  /// No description provided for @activeChallenges.
  ///
  /// In en, this message translates to:
  /// **'Active Challenges'**
  String get activeChallenges;

  /// No description provided for @completeDailyGoals.
  ///
  /// In en, this message translates to:
  /// **'Complete daily goals to earn badges'**
  String get completeDailyGoals;

  /// No description provided for @yourBadges.
  ///
  /// In en, this message translates to:
  /// **'Your Badges'**
  String get yourBadges;

  /// No description provided for @earnBadges.
  ///
  /// In en, this message translates to:
  /// **'Earn badges by maintaining your streak'**
  String get earnBadges;

  /// No description provided for @keepYourStreak.
  ///
  /// In en, this message translates to:
  /// **'Keep Your Streak Going'**
  String get keepYourStreak;

  /// No description provided for @sevenDayLogStreak.
  ///
  /// In en, this message translates to:
  /// **'7-Day Log Streak'**
  String get sevenDayLogStreak;

  /// No description provided for @logFoodEveryDay.
  ///
  /// In en, this message translates to:
  /// **'Log food every day for 7 days'**
  String get logFoodEveryDay;

  /// No description provided for @hydrationHero.
  ///
  /// In en, this message translates to:
  /// **'Hydration Hero'**
  String get hydrationHero;

  /// No description provided for @hitWaterGoal.
  ///
  /// In en, this message translates to:
  /// **'Hit your water goal 5 days in a row'**
  String get hitWaterGoal;

  /// No description provided for @moveIt.
  ///
  /// In en, this message translates to:
  /// **'Move It'**
  String get moveIt;

  /// No description provided for @completeExerciseLogs.
  ///
  /// In en, this message translates to:
  /// **'Complete exercise logs 5 times this week'**
  String get completeExerciseLogs;

  /// No description provided for @foodLogged.
  ///
  /// In en, this message translates to:
  /// **'Food Logged'**
  String get foodLogged;

  /// No description provided for @exerciseCompleted.
  ///
  /// In en, this message translates to:
  /// **'Exercise Completed'**
  String get exerciseCompleted;

  /// No description provided for @waterGoal.
  ///
  /// In en, this message translates to:
  /// **'Water Goal'**
  String get waterGoal;

  /// No description provided for @stepsGoal.
  ///
  /// In en, this message translates to:
  /// **'Steps Goal'**
  String get stepsGoal;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @startYourStreak.
  ///
  /// In en, this message translates to:
  /// **'Start your streak today!'**
  String get startYourStreak;

  /// No description provided for @keepGoingStreak.
  ///
  /// In en, this message translates to:
  /// **'Keep going! You\'re doing great.'**
  String get keepGoingStreak;

  /// No description provided for @onFireStreak.
  ///
  /// In en, this message translates to:
  /// **'On fire! Don\'t break the chain.'**
  String get onFireStreak;

  /// No description provided for @incredibleConsistency.
  ///
  /// In en, this message translates to:
  /// **'Incredible consistency! Keep it up.'**
  String get incredibleConsistency;

  /// No description provided for @legendaryStreak.
  ///
  /// In en, this message translates to:
  /// **'Legendary! You\'re unstoppable.'**
  String get legendaryStreak;

  /// No description provided for @completeGoalsUnlock.
  ///
  /// In en, this message translates to:
  /// **'Complete your daily goals to unlock amazing badges and track your progress on your fitness journey.'**
  String get completeGoalsUnlock;

  /// No description provided for @foodLog.
  ///
  /// In en, this message translates to:
  /// **'Food Log'**
  String get foodLog;

  /// No description provided for @todaysCalories.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Calories'**
  String get todaysCalories;

  /// No description provided for @breakfast.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get breakfast;

  /// No description provided for @lunch.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get lunch;

  /// No description provided for @dinner.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get dinner;

  /// No description provided for @snacks.
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get snacks;

  /// No description provided for @searchFood.
  ///
  /// In en, this message translates to:
  /// **'Search Food'**
  String get searchFood;

  /// No description provided for @findFromAdmin.
  ///
  /// In en, this message translates to:
  /// **'Find from admin or your foods'**
  String get findFromAdmin;

  /// No description provided for @restaurant.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get restaurant;

  /// No description provided for @browseRestaurants.
  ///
  /// In en, this message translates to:
  /// **'Browse restaurants & menus'**
  String get browseRestaurants;

  /// No description provided for @createMeal.
  ///
  /// In en, this message translates to:
  /// **'Create Meal'**
  String get createMeal;

  /// No description provided for @buildWithIngredients.
  ///
  /// In en, this message translates to:
  /// **'Build with ingredients & calc calories'**
  String get buildWithIngredients;

  /// No description provided for @kcal.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get kcal;

  /// No description provided for @xServing.
  ///
  /// In en, this message translates to:
  /// **'x serving'**
  String get xServing;

  /// No description provided for @searchFoods.
  ///
  /// In en, this message translates to:
  /// **'Search foods…'**
  String get searchFoods;

  /// No description provided for @allFoods.
  ///
  /// In en, this message translates to:
  /// **'All Foods'**
  String get allFoods;

  /// No description provided for @myFoods.
  ///
  /// In en, this message translates to:
  /// **'My Foods'**
  String get myFoods;

  /// No description provided for @noFoodsFound.
  ///
  /// In en, this message translates to:
  /// **'No foods found'**
  String get noFoodsFound;

  /// No description provided for @logExercise.
  ///
  /// In en, this message translates to:
  /// **'Log Exercise'**
  String get logExercise;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @cardio.
  ///
  /// In en, this message translates to:
  /// **'Cardio'**
  String get cardio;

  /// No description provided for @strength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get strength;

  /// No description provided for @sports.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get sports;

  /// No description provided for @others.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get others;

  /// No description provided for @noExercisesFound.
  ///
  /// In en, this message translates to:
  /// **'No exercises found'**
  String get noExercisesFound;

  /// No description provided for @recentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent Activity'**
  String get recentActivity;

  /// No description provided for @searchExercises.
  ///
  /// In en, this message translates to:
  /// **'Search exercises...'**
  String get searchExercises;

  /// No description provided for @enterCaloriesBurned.
  ///
  /// In en, this message translates to:
  /// **'Enter calories burned'**
  String get enterCaloriesBurned;

  /// No description provided for @pleaseEnterCalories.
  ///
  /// In en, this message translates to:
  /// **'Please enter the calories you burned.'**
  String get pleaseEnterCalories;

  /// No description provided for @failedToLogExercise.
  ///
  /// In en, this message translates to:
  /// **'Failed to log exercise. Please try again.'**
  String get failedToLogExercise;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get steps;

  /// No description provided for @water.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get water;

  /// No description provided for @aiMealPlan.
  ///
  /// In en, this message translates to:
  /// **'AI Meal Plan'**
  String get aiMealPlan;

  /// No description provided for @personalizedNutrition.
  ///
  /// In en, this message translates to:
  /// **'Personalized nutrition built for your goals'**
  String get personalizedNutrition;

  /// No description provided for @newPlan.
  ///
  /// In en, this message translates to:
  /// **'NEW PLAN'**
  String get newPlan;

  /// No description provided for @generateAPlan.
  ///
  /// In en, this message translates to:
  /// **'Generate a Plan'**
  String get generateAPlan;

  /// No description provided for @planDuration.
  ///
  /// In en, this message translates to:
  /// **'Plan Duration'**
  String get planDuration;

  /// No description provided for @generatePlan.
  ///
  /// In en, this message translates to:
  /// **'Generate Plan'**
  String get generatePlan;

  /// No description provided for @pastPlans.
  ///
  /// In en, this message translates to:
  /// **'Past Plans'**
  String get pastPlans;

  /// No description provided for @noPlansYet.
  ///
  /// In en, this message translates to:
  /// **'No plans yet'**
  String get noPlansYet;

  /// No description provided for @generateFirstPlan.
  ///
  /// In en, this message translates to:
  /// **'Generate your first plan above'**
  String get generateFirstPlan;

  /// No description provided for @mealPlan.
  ///
  /// In en, this message translates to:
  /// **'Meal Plan'**
  String get mealPlan;

  /// No description provided for @ingredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get ingredients;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @halalRequired.
  ///
  /// In en, this message translates to:
  /// **'Halal Required'**
  String get halalRequired;

  /// No description provided for @nutritionProfile.
  ///
  /// In en, this message translates to:
  /// **'Nutrition Profile'**
  String get nutritionProfile;

  /// No description provided for @basicDetails.
  ///
  /// In en, this message translates to:
  /// **'Basic Details'**
  String get basicDetails;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get goal;

  /// No description provided for @weightLoss.
  ///
  /// In en, this message translates to:
  /// **'Weight Loss'**
  String get weightLoss;

  /// No description provided for @muscleGain.
  ///
  /// In en, this message translates to:
  /// **'Muscle Gain'**
  String get muscleGain;

  /// No description provided for @maintain.
  ///
  /// In en, this message translates to:
  /// **'Maintain'**
  String get maintain;

  /// No description provided for @weightGain.
  ///
  /// In en, this message translates to:
  /// **'Weight Gain'**
  String get weightGain;

  /// No description provided for @activityLevel.
  ///
  /// In en, this message translates to:
  /// **'Activity Level'**
  String get activityLevel;

  /// No description provided for @sedentary.
  ///
  /// In en, this message translates to:
  /// **'Sedentary'**
  String get sedentary;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @moderate.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get moderate;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @veryActive.
  ///
  /// In en, this message translates to:
  /// **'Very Active'**
  String get veryActive;

  /// No description provided for @dietPreference.
  ///
  /// In en, this message translates to:
  /// **'Diet Preference'**
  String get dietPreference;

  /// No description provided for @veg.
  ///
  /// In en, this message translates to:
  /// **'Veg'**
  String get veg;

  /// No description provided for @keto.
  ///
  /// In en, this message translates to:
  /// **'Keto'**
  String get keto;

  /// No description provided for @vegan.
  ///
  /// In en, this message translates to:
  /// **'Vegan'**
  String get vegan;

  /// No description provided for @halal.
  ///
  /// In en, this message translates to:
  /// **'Halal'**
  String get halal;

  /// No description provided for @mealsPerDay.
  ///
  /// In en, this message translates to:
  /// **'Meals Per Day'**
  String get mealsPerDay;

  /// No description provided for @additionalDetails.
  ///
  /// In en, this message translates to:
  /// **'Additional Details'**
  String get additionalDetails;

  /// No description provided for @anyOtherNotes.
  ///
  /// In en, this message translates to:
  /// **'Any other notes'**
  String get anyOtherNotes;

  /// No description provided for @createMealTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Meal'**
  String get createMealTitle;

  /// No description provided for @addMealPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add Meal Photo'**
  String get addMealPhoto;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @addIngredients.
  ///
  /// In en, this message translates to:
  /// **'Add Ingredients'**
  String get addIngredients;

  /// No description provided for @addAtLeastOneIngredient.
  ///
  /// In en, this message translates to:
  /// **'Add at least one ingredient'**
  String get addAtLeastOneIngredient;

  /// No description provided for @saveAndLogMeal.
  ///
  /// In en, this message translates to:
  /// **'Save & Log Meal'**
  String get saveAndLogMeal;

  /// No description provided for @pleaseEnterMealName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a meal name'**
  String get pleaseEnterMealName;

  /// No description provided for @searchIngredients.
  ///
  /// In en, this message translates to:
  /// **'Search ingredients…'**
  String get searchIngredients;

  /// No description provided for @restaurants.
  ///
  /// In en, this message translates to:
  /// **'Restaurants'**
  String get restaurants;

  /// No description provided for @noRestaurantsFound.
  ///
  /// In en, this message translates to:
  /// **'No restaurants found'**
  String get noRestaurantsFound;

  /// No description provided for @menuNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Menu not available'**
  String get menuNotAvailable;

  /// No description provided for @choosePortion.
  ///
  /// In en, this message translates to:
  /// **'Choose Portion'**
  String get choosePortion;

  /// No description provided for @servings.
  ///
  /// In en, this message translates to:
  /// **'Servings'**
  String get servings;

  /// No description provided for @logFood.
  ///
  /// In en, this message translates to:
  /// **'Log Food'**
  String get logFood;

  /// No description provided for @failedToLog.
  ///
  /// In en, this message translates to:
  /// **'Failed to log'**
  String get failedToLog;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Network error'**
  String get networkError;

  /// No description provided for @failedToLogFood.
  ///
  /// In en, this message translates to:
  /// **'Failed to log food'**
  String get failedToLogFood;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @subscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subscription;

  /// No description provided for @getPremium.
  ///
  /// In en, this message translates to:
  /// **'Get Premium'**
  String get getPremium;

  /// No description provided for @unlockAllFeatures.
  ///
  /// In en, this message translates to:
  /// **'Unlock all features of CalorAI'**
  String get unlockAllFeatures;

  /// No description provided for @restorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchases'**
  String get restorePurchases;

  /// No description provided for @alreadySubscribed.
  ///
  /// In en, this message translates to:
  /// **'Already subscribed? Restore your access'**
  String get alreadySubscribed;

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// No description provided for @breakfastReminder.
  ///
  /// In en, this message translates to:
  /// **'Breakfast Reminder'**
  String get breakfastReminder;

  /// No description provided for @breakfastTime.
  ///
  /// In en, this message translates to:
  /// **'8:00 AM — daily'**
  String get breakfastTime;

  /// No description provided for @lunchReminder.
  ///
  /// In en, this message translates to:
  /// **'Lunch Reminder'**
  String get lunchReminder;

  /// No description provided for @lunchTime.
  ///
  /// In en, this message translates to:
  /// **'1:00 PM — daily'**
  String get lunchTime;

  /// No description provided for @dinnerReminder.
  ///
  /// In en, this message translates to:
  /// **'Dinner Reminder'**
  String get dinnerReminder;

  /// No description provided for @dinnerTime.
  ///
  /// In en, this message translates to:
  /// **'7:00 PM — daily'**
  String get dinnerTime;

  /// No description provided for @waterReminders.
  ///
  /// In en, this message translates to:
  /// **'Water Reminders'**
  String get waterReminders;

  /// No description provided for @waterReminderTime.
  ///
  /// In en, this message translates to:
  /// **'Every 2 hours (8 AM – 8 PM)'**
  String get waterReminderTime;

  /// No description provided for @waterPerEntry.
  ///
  /// In en, this message translates to:
  /// **'Water Per Entry'**
  String get waterPerEntry;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// No description provided for @signOutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of your CalorAI account'**
  String get signOutSubtitle;

  /// No description provided for @dangerZone.
  ///
  /// In en, this message translates to:
  /// **'Danger Zone'**
  String get dangerZone;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete your account and all data'**
  String get deleteAccountSubtitle;

  /// No description provided for @legal.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get legal;

  /// No description provided for @scientificSources.
  ///
  /// In en, this message translates to:
  /// **'Scientific Sources'**
  String get scientificSources;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// No description provided for @appleHealth.
  ///
  /// In en, this message translates to:
  /// **'Apple Health'**
  String get appleHealth;

  /// No description provided for @healthDataAccess.
  ///
  /// In en, this message translates to:
  /// **'Health Data Access'**
  String get healthDataAccess;

  /// No description provided for @waterPerEntry_ml.
  ///
  /// In en, this message translates to:
  /// **'{ml} ml per tap'**
  String waterPerEntry_ml(int ml);

  /// No description provided for @myProfile.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get myProfile;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed'**
  String get saveFailed;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @heightCm.
  ///
  /// In en, this message translates to:
  /// **'Height (cm)'**
  String get heightCm;

  /// No description provided for @weightKg.
  ///
  /// In en, this message translates to:
  /// **'Weight (kg)'**
  String get weightKg;

  /// No description provided for @planSettings.
  ///
  /// In en, this message translates to:
  /// **'Plan Settings'**
  String get planSettings;

  /// No description provided for @planDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Plan Duration'**
  String get planDurationLabel;

  /// No description provided for @mealsPerDayLabel.
  ///
  /// In en, this message translates to:
  /// **'Meals per Day'**
  String get mealsPerDayLabel;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logOut;

  /// No description provided for @dietPreferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Diet Preference'**
  String get dietPreferenceLabel;

  /// No description provided for @nonVeg.
  ///
  /// In en, this message translates to:
  /// **'Non-Veg'**
  String get nonVeg;

  /// No description provided for @profileSetup.
  ///
  /// In en, this message translates to:
  /// **'Profile Setup'**
  String get profileSetup;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of Birth'**
  String get dateOfBirth;

  /// No description provided for @selectDateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Select date of birth'**
  String get selectDateOfBirth;

  /// No description provided for @burnFatGoal.
  ///
  /// In en, this message translates to:
  /// **'Burn fat & reach a healthy weight'**
  String get burnFatGoal;

  /// No description provided for @maintainWeightGoal.
  ///
  /// In en, this message translates to:
  /// **'Stay at your current weight'**
  String get maintainWeightGoal;

  /// No description provided for @buildMuscleGoal.
  ///
  /// In en, this message translates to:
  /// **'Build strength & lean muscle'**
  String get buildMuscleGoal;

  /// No description provided for @ketoDietGoal.
  ///
  /// In en, this message translates to:
  /// **'Low-carb, high-fat eating'**
  String get ketoDietGoal;

  /// No description provided for @intermittentFasting.
  ///
  /// In en, this message translates to:
  /// **'Intermittent Fasting'**
  String get intermittentFasting;

  /// No description provided for @intermittentFastingGoal.
  ///
  /// In en, this message translates to:
  /// **'Time-restricted eating windows'**
  String get intermittentFastingGoal;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @any.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get any;

  /// No description provided for @premiumTitle.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premiumTitle;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @youArePremiumMember.
  ///
  /// In en, this message translates to:
  /// **'You\'re a Premium member!'**
  String get youArePremiumMember;

  /// No description provided for @enjoyAllFeatures.
  ///
  /// In en, this message translates to:
  /// **'Enjoy all features of CalorAI.'**
  String get enjoyAllFeatures;

  /// No description provided for @noPlansAvailable.
  ///
  /// In en, this message translates to:
  /// **'No plans available at this time.'**
  String get noPlansAvailable;

  /// No description provided for @unableToLoadPlans.
  ///
  /// In en, this message translates to:
  /// **'Unable to load plans.\nPlease check your connection and try again.'**
  String get unableToLoadPlans;

  /// No description provided for @unlockCaloraiPremium.
  ///
  /// In en, this message translates to:
  /// **'Unlock CalorAI Premium'**
  String get unlockCaloraiPremium;

  /// No description provided for @everythingYouNeed.
  ///
  /// In en, this message translates to:
  /// **'Everything you need to reach your health goals.'**
  String get everythingYouNeed;

  /// No description provided for @startExploring.
  ///
  /// In en, this message translates to:
  /// **'Start Exploring'**
  String get startExploring;

  /// No description provided for @bestValue.
  ///
  /// In en, this message translates to:
  /// **'BEST VALUE'**
  String get bestValue;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @billedEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'Billed every month'**
  String get billedEveryMonth;

  /// No description provided for @annual.
  ///
  /// In en, this message translates to:
  /// **'Annual'**
  String get annual;

  /// No description provided for @billedOnceAYear.
  ///
  /// In en, this message translates to:
  /// **'Billed once a year — save 50%'**
  String get billedOnceAYear;

  /// No description provided for @restoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring...'**
  String get restoring;

  /// No description provided for @subscriptionsAutoRenew.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions auto-renew unless cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in your App Store settings.'**
  String get subscriptionsAutoRenew;

  /// No description provided for @aiFoodScanner.
  ///
  /// In en, this message translates to:
  /// **'AI Food Scanner — instant calorie & macro detection from photos'**
  String get aiFoodScanner;

  /// No description provided for @personalizedMealPlans.
  ///
  /// In en, this message translates to:
  /// **'Personalised AI Meal Plans — tailored to your goals daily'**
  String get personalizedMealPlans;

  /// No description provided for @unlimitedTracking.
  ///
  /// In en, this message translates to:
  /// **'Unlimited Calorie & Macro Tracking — no daily cap'**
  String get unlimitedTracking;

  /// No description provided for @workoutLogging.
  ///
  /// In en, this message translates to:
  /// **'Workout Logging — log exercises and track calories burned'**
  String get workoutLogging;

  /// No description provided for @waterTracking.
  ///
  /// In en, this message translates to:
  /// **'Water Intake Tracking — hit your daily hydration goal'**
  String get waterTracking;

  /// No description provided for @stepCounter.
  ///
  /// In en, this message translates to:
  /// **'Step Counter — connected to Apple Health'**
  String get stepCounter;

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get termsOfUse;

  /// No description provided for @kCalBurned.
  ///
  /// In en, this message translates to:
  /// **'kcal burned'**
  String get kCalBurned;

  /// No description provided for @kCalRemaining.
  ///
  /// In en, this message translates to:
  /// **'kcal remaining'**
  String get kCalRemaining;

  /// No description provided for @kCalRemainingNet.
  ///
  /// In en, this message translates to:
  /// **'kcal remaining (net)'**
  String get kCalRemainingNet;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'de',
        'en',
        'es',
        'fr',
        'it',
        'nl',
        'ru'
      ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'nl':
      return AppLocalizationsNl();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
