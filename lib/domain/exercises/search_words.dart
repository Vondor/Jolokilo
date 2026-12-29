// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';

/// Other words people in a gym type, in English, German and Polish. Most names
/// of the list exist only in English; with these, "Kurzhantel Rudern" and
/// "wiosłowanie hantlami" find "Dumbbell Row" all the same. They are only
/// searched, never shown.
///
/// The key has one or more words, or pairs of words written as one, of an
/// English name. Accents, capitals and endings of up to two letters make no
/// difference, so one form of a word is enough in most cases.
const wordsForNames = {
  // Movements
  'squat squats': 'Kniebeuge przysiad',
  'lunge lunges': 'Ausfallschritt wykroki zakroki',
  'deadlift deadlifts': 'Kreuzheben martwy ciąg',
  'romaniandeadlift': 'RDL',
  'militarypress overheadpress': 'OHP military Schulterdrücken barki',
  'press presses': 'drücken Presse wyciskanie',
  'benchpress': 'Bankdrücken wyciskanie leżąc',
  'inclinepress': 'Bank ławce leżąc',
  'chestpress': 'Brustpresse',
  'legpress': 'Beinpresse suwnica',
  'shoulderpress': 'Schulterdrücken Schulterpresse barki',
  'row rows': 'Rudern wiosłowanie',
  'curl curls': 'Curls beugen uginanie',
  'extension extensions': 'strecken Strecker prostowanie',
  'raise raises': 'heben unoszenie wznosy',
  'pushup pushups': 'Liegestütz pompki press-up',
  'pullup pullups chinup chin chins': 'Klimmzug podciąganie drążek',
  'pulldown pulldowns': 'Latzug Latziehen ściąganie drążka',
  'situp situps': 'Bauchaufzug brzuszki',
  'crunch crunches': 'Bauchpresse brzuszki spięcia',
  'fly flye flyes': 'Flys Fliegende Butterfly rozpiętki',
  'butterfly': 'Fliegende rozpiętki',
  'lateral laterals': 'Seitheben seitlich bokiem',
  'shrug shrugs': 'Nackenheben Schulterheben szrugsy wzruszanie',
  'dip dips': 'Barrenstütz poręcze',
  'plank': 'Unterarmstütz Planke deska podpór',
  'bridge bridges': 'Beckenheben Brücke mostek',
  'hyperextension hyperextensions': 'Rückenstrecker prostowanie grzbietu',
  'skullcrusher': 'Stirndrücken wyciskanie francuskie',
  'facepull': 'Gesichtsziehen przyciąganie do twarzy',
  'rollout': 'Bauchroller Bauchrad ab wheel kółko',
  'jump jumps hop hops': 'Sprung springen skok',
  'stepup stepups steps': 'Aufsteigen wejścia',
  'twist twists': 'Drehung skręty',
  'woodchop': 'Holzhacker drwal',
  'snatch': 'Reißen rwanie',
  'clean': 'Umsetzen zarzut',
  'jerk': 'Stoßen podrzut',
  'mountainclimbers': 'Bergsteiger wspinaczka',
  'preacher': 'Scottcurl Scottbank modlitewnik',
  'concentration': 'Konzentrationscurls',
  'hammer': 'młotkowe',
  // Position and grip
  'bench': 'Bank ławka ławce',
  'incline': 'Schrägbank schräg skos skośna',
  'decline': 'Negativbank negativ skos ujemny',
  'flat': 'Flachbank płaska',
  'seated': 'sitzend siedząc',
  'standing': 'stehend stojąc',
  'lying': 'liegend leżąc',
  'kneeling': 'kniend klęcząc',
  'hanging': 'hängend zwisie',
  'bentover': 'vorgebeugt opadzie',
  'upright': 'aufrecht',
  'overhead': 'Überkopf nad głowę',
  'front': 'vorn Front przodem',
  'reverse': 'umgekehrt odwrotne',
  'onearm singlearm': 'einarmig jednorącz',
  'oneleg singleleg onelegged': 'einbeinig jednonóż',
  'alternating alternate': 'abwechselnd naprzemiennie',
  'closegrip': 'eng enger Griff wąsko wąski chwyt',
  'widegrip': 'breit breiter Griff szeroko szeroki chwyt',
  // Body
  'arm': 'Arm ramię',
  'leg legs': 'Bein nogi',
  'knee knees': 'Knie kolana',
  'hip': 'Hüfte biodra',
  'wrist': 'Handgelenk Unterarm nadgarstek',
  'shoulder': 'Schulter barki',
  'chest': 'Brust klatka',
  'back': 'Rücken plecy',
  'biceps bicep': 'Bizeps',
  'triceps tricep': 'Trizeps',
  'calf': 'Waden łydki wspięcia',
  'glute butt': 'Gesäß Po pośladki',
  // Equipment that the list does not know as such
  'ez': 'SZ Curlstange łamany',
  'smith': 'Multipresse suwnica Smitha',
  'rope ropes': 'Seil lina',
  'sled': 'Schlitten sanki',
  'chain chains': 'Ketten łańcuchy',
};

/// The words of `docs/EXERCISES.md` for equipment.
const wordsForEquipment = {
  'barbell': 'barbell Langhantel Hantelstange sztanga',
  'dumbbell': 'dumbbell Kurzhantel Hantel hantle hantlami sztangielki',
  'cable': 'cable Kabelzug Seilzug wyciąg linka',
  'machine': 'machine Maschine Gerät maszyna',
  'kettlebell': 'kettlebell Kugelhantel odważnik kulowy',
  'ez_bar': 'ez curl bar SZ-Stange gryf łamany',
  'medicine_ball': 'medicine ball Medizinball piłka lekarska',
  'bodyweight': 'bodyweight Körpergewicht ohne Geräte masa ciała bez sprzętu',
  'bands': 'resistance bands Theraband Gummiband guma taśma',
  'exercise_ball': 'swiss ball Gymnastikball piłka gimnastyczna',
  'foam_roll': 'foam roller Faszienrolle wałek',
};

/// For the muscles an exercise mainly trains.
const wordsForMuscles = {
  TrainedMuscle.upperBack: 'upper back traps oberer Rücken Nacken plecy kaptur',
  TrainedMuscle.lats: 'lats back Latissimus Rücken plecy najszerszy',
  TrainedMuscle.lowerBack: 'lower back unterer Rücken plecy dół lędźwie',
  TrainedMuscle.frontShoulders: 'front shoulders delts Schulter vorn barki',
  TrainedMuscle.sideShoulders: 'side shoulders delts Schulter seitlich barki',
  TrainedMuscle.rearShoulders: 'rear shoulders delts Schulter hinten barki tył',
  TrainedMuscle.chest: 'chest pecs Brust klatka piersiowa',
  TrainedMuscle.biceps: 'biceps arms Bizeps Arme ramiona',
  TrainedMuscle.triceps: 'triceps arms Trizeps Arme ramiona',
  TrainedMuscle.forearms: 'forearms Unterarme przedramiona',
  TrainedMuscle.abs: 'abs core Bauch brzuch',
  TrainedMuscle.sideAbs:
      'side abs obliques core seitlicher Bauch boki skośne '
      'brzuch',
  TrainedMuscle.glutes: 'glutes butt Gesäß Po pośladki',
  TrainedMuscle.frontThighs:
      'front thighs quads legs Oberschenkel vorn '
      'Quadrizeps Beine uda nogi czworogłowy',
  TrainedMuscle.backThighs:
      'back thighs hamstrings legs Oberschenkel hinten '
      'Beine uda nogi dwugłowy',
  TrainedMuscle.innerThighs:
      'inner thighs adductors legs Oberschenkel innen '
      'Adduktoren Beine uda nogi przywodziciele',
  TrainedMuscle.calves: 'calves legs Waden Beine łydki nogi',
  TrainedMuscle.neck: 'neck Nacken Hals kark szyja',
  TrainedMuscle.outerHips:
      'outer hips abductors Hüfte außen Abduktoren biodra '
      'odwodziciele',
};

/// Words that say nothing about an exercise. Left out of what is typed, unless
/// there is nothing else.
const smallWords = {
  ...{'a', 'an', 'and', 'at', 'for', 'of', 'on', 'the', 'to', 'with'},
  ...{'am', 'auf', 'das', 'dem', 'den', 'der', 'die', 'im', 'in', 'mit'},
  ...{'und', 'zur', 'zum', 'do', 'i', 'na', 'w', 'z', 'ze'},
};
