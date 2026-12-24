/// Keeps words that belong together on one line, such as `9:00 am`.
String glue(String text) => text.replaceAll(' ', '\u00A0');
