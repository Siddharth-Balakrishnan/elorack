import 'package:flutter/material.dart';

/// Centralised Obsidian Studio semantic color tokens extracted from the
/// six approved EloRack reference images.
///
/// Warm obsidian charcoal & brown-neutral undertones — never cool slate or
/// pure black/white for UI chrome and typography.
class ObsidianColors {
  ObsidianColors._();

  // Canvas & Surfaces
  static const Color canvas = Color(0xFF151211);
  static const Color canvasTop = Color(0xFF1A1614);
  static const Color canvasBottom = Color(0xFF120F0E);
  static const Color surfacePrimary = Color(0xFF201C19);
  static const Color surfaceSecondary = Color(0xFF26221F);
  static const Color surfaceElevated = Color(0xFF2D2824);
  static const Color rackSurface = Color(0xFF1C1816);
  static const Color rackSurfaceAlt = Color(0xFF1E1A18);
  static const Color heroBlob = Color(0xFF2A2420);
  static const Color tornPaper = Color(0xFF2F2823);
  static const Color tape = Color(0xFFA69172);
  static const Color dockSurface = Color(0xFF211E1C);

  // Borders & Dividers
  static const Color outline = Color(0xFF3E3832);
  static const Color outlineSubtle = Color(0xFF2F2A25);
  static const Color outlineStrong = Color(0xFF524A42);

  // Text Hierarchy (soft warm cream)
  static const Color textPrimary = Color(0xFFF2ECE1);
  static const Color textSecondary = Color(0xFFB7B0A5);
  static const Color textMuted = Color(0xFF837C73);
  static const Color textInverse = Color(0xFF191512);

  // Botanical Sage Green (availability, primary CTAs, active Scan/Settings)
  static const Color sage = Color(0xFFA6C49D);
  static const Color sageBright = Color(0xFFB5D2AC);
  static const Color sageSoft = Color(0xFF8EAD85);
  static const Color sageFill = Color(0xFF64785D);
  static const Color sageFillPressed = Color(0xFF56684F);
  static const Color sagePill = Color(0xFF768F6B);
  static const Color sageTint = Color(0xFF2B3327);
  static const Color sageBorder = Color(0xFF5B6E54);
  static const Color ledGreen = Color(0xFF7DC879);

  // Warm Sand (brand accents, quick-add button, active Vault/Projects nav)
  static const Color sand = Color(0xFFDFBB8D);
  static const Color sandMuted = Color(0xFFC5A379);
  static const Color sandTint = Color(0xFF332A23);
  static const Color sandBorder = Color(0xFF5C4A3A);

  // Semantic Status
  static const Color amber = Color(0xFFE9B46F);
  static const Color amberTint = Color(0xFF342718);
  static const Color coral = Color(0xFFED9279);
  static const Color coralSticker = Color(0xFFF29A81);
  static const Color coralTint = Color(0xFF38211C);

  // Annotations & Maker Personality
  static const Color stickyYellow = Color(0xFFEECA79);
  static const Color stickyInk = Color(0xFF231D16);
  static const Color coffeeRing = Color(0xFF6F4E2E);
  static const Color dotGrid = Color(0xFF50483E);
  static const Color hatchGreen = Color(0xFF7CA076);
  static const Color doodleCream = Color(0xFFD8D0C2);

  // Hardware Category Subtle Accents
  static const Color catMicrocontroller = sage;
  static const Color catSensor = Color(0xFF96BFB8);
  static const Color catActuator = sand;
  static const Color catCommunication = amber;
  static const Color catPower = coral;
  static const Color catDisplay = Color(0xFFC9A6C4);
  static const Color catPassives = textSecondary;
  static const Color catMisc = Color(0xFFB3AA9C);

  // Segment Track
  static const Color segmentEmpty = Color(0xFF3E3833);
}
