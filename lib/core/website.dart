/// Pages of the public website (`website/` in this repository, published
/// to Cloudflare Pages). The Support popup opens them.
abstract final class Website {
  static final Uri home = Uri.parse('https://encoresheets.com/');

  static final Uri guide = home.resolve('guide/');
  static final Uri help = home.resolve('help');
  static final Uri news = home.resolve('news');
  static final Uri privacy = home.resolve('privacy');
}
