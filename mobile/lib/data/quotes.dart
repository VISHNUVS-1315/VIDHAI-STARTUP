import 'package:shared_preferences/shared_preferences.dart';

/// (Tamil, English). A new one each time the app is opened.
const quotes = <(String, String)>[
  ('விதைப்பது நம்பிக்கை, அறுப்பது உழைப்பு.', 'You sow hope and reap hard work.'),
  ('இன்று ஊற்றும் நீர், நாளை விளையும் பொன்.', "Today's water is tomorrow's golden grain."),
  ('மண்ணை நேசி; அது உன்னைக் கைவிடாது.', 'Care for the soil and it will care for you.'),
  ('உழவன் கை ஓய்ந்தால், உலகின் பசி ஓயாது.', 'When farmers rest, hunger does not.'),
  ('சிறு விதைக்குள் ஒரு பெரிய வயல் உறங்குகிறது.', 'A whole field sleeps inside a small seed.'),
  ('பொறுமையே விவசாயத்தின் முதல் உரம்.', 'Patience is the first fertilizer.'),
  ('விடியலோடு எழுபவனுக்கு வயல் வழிவிடும்.', 'The field opens up to an early riser.'),
  ('ஒவ்வொரு நாற்றும் ஒரு புதிய தொடக்கம்.', 'Every seedling is a fresh start.'),
  ('வேர் வலுவானால், புயலும் வணங்கும்.', 'Strong roots can face any storm.'),
  ('நீ வளர்ப்பது பயிர் மட்டுமல்ல, ஊரின் உயிர்.', 'You grow more than crops; you keep a village alive.'),
];

Future<int> nextQuote() async {
  final prefs = await SharedPreferences.getInstance();
  final i = ((prefs.getInt('quote') ?? -1) + 1) % quotes.length;
  await prefs.setInt('quote', i);
  return i;
}
