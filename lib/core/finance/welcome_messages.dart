/// 20 short, warm, personalized welcome messages for the Home screen & pinned app bar.
/// Every message is concise so it fits beautifully underneath "Smart Money" when collapsed.
class WelcomeMessages {
  WelcomeMessages._();

  static const List<String> _templates = [
    'Welcome back, {name}!',
    'Good to see you, {name}!',
    'Hello again, {name}!',
    'Ready to shine, {name}?',
    'Make today count, {name}!',
    'Stay smart, {name}!',
    'Cheers to progress, {name}!',
    'Money moves, {name}!',
    'Great day ahead, {name}!',
    'Keep it steady, {name}!',
    'Smart choices, {name}!',
    'You’ve got this, {name}!',
    'Bright future ahead, {name}!',
    'Track with ease, {name}!',
    'Grow stronger, {name}!',
    'Nice seeing you, {name}!',
    'Stay on top, {name}!',
    'Goals in sight, {name}!',
    'Fresh start, {name}!',
    'Onward & upward, {name}!',
  ];

  static int get count => _templates.length;

  static String formatAt(int index, String? userName) {
    final safeIdx =
        ((index % _templates.length) + _templates.length) % _templates.length;
    final clean = (userName ?? '').trim();
    final firstName = clean.isEmpty
        ? 'Friend'
        : clean.split(RegExp(r'\s+')).first;
    return _templates[safeIdx].replaceAll('{name}', firstName);
  }
}
