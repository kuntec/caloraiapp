import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/allergy_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/chat_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/choice_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/hero_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/info_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/input_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/profile_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/wheel_steps.dart';

/// Ordered registry of the 28 onboarding screens. Ids must be unique.
final List<OnboardingStep> onboardingSteps = <OnboardingStep>[
  IntroStep(), // 1
  RevealStep(), // 2
  MeetStep(), // 3
  NameCompanionStep(), // 4
  UserNameStep(), // 5
  ReactionStep(), // 6
  PersonalityStep(), // 7
  GoalStep(), // 8
  ProgressInfoStep(), // 9
  ChoiceChatStep.triedTracking(), // 10
  RemindersIntroStep(), // 11
  ChoiceChatStep.reminderPrefs(), // 12
  ChoiceChatStep.mealsPerDay(), // 13
  EatingScheduleStep(), // 14
  ChoiceChatStep.fasting(), // 15
  ChoiceChatStep.eatingPlaces(), // 16
  ChoiceChatStep.diet(), // 17
  AllergiesStep(), // 18
  ChoiceChatStep.hydration(), // 19
  HealthGuidanceStep(), // 20
  ChoiceChatStep.challenges(), // 21
  ProfileIntroStep(), // 22
  ChoiceChatStep.gender(), // 23
  AgeStep(), // 24
  BodyStep(), // 25
  TargetWeightStep(), // 26
  ChoiceChatStep.activity(), // 27
  FinalStep(), // 28
];
