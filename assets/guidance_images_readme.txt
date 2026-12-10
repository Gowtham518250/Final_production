GUIDANCE IMAGES SETUP
======================

The user guidance page now uses images instead of custom illustrations.
Please add the following images to the assets folder:

1. guidance_independent.png
   - For the "I can use the app myself" card (independent mode)
   - Should show a person using a phone independently

2. guidance_guided.png
   - For the "I need step-by-step guidance" card (guided mode)
   - Should show two people with guidance/instruction context

Save these images in: D:\retail_mind\FinalProduction_clean_20261023\assets\

After adding the images, run:
flutter pub get
flutter run

The app will automatically use the new images if they exist.
If the images are missing, it will fall back to the custom illustrations.
