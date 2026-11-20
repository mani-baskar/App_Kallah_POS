/// Developer-controlled presentation styles, never customer layout options.
///
/// These IDs are stable: other Flutter projects can reuse them without
/// importing any KALLAH-specific screens, services or settings.
enum UiHorizontalStyle {
  circleOutline,
  roundedTiles,
  premiumCards,
  pillChips,
  imageBadgeTiles,
  minimalTiles,
  gradientCards,
  softGlassChips,
  circularFilledAvatars,
  editorialMiniCards,
  ticketPromoCards,
  doubleLayerCards,
  iconTopSquares,
  mixedMediaCards,
}

extension UiHorizontalStyleInfo on UiHorizontalStyle {
  String get id => switch (this) {
    UiHorizontalStyle.circleOutline => 'circle_outline',
    UiHorizontalStyle.roundedTiles => 'rounded_tiles',
    UiHorizontalStyle.premiumCards => 'premium_cards',
    UiHorizontalStyle.pillChips => 'pill_chips',
    UiHorizontalStyle.imageBadgeTiles => 'image_badge_tiles',
    UiHorizontalStyle.minimalTiles => 'minimal_tiles',
    UiHorizontalStyle.gradientCards => 'gradient_cards',
    UiHorizontalStyle.softGlassChips => 'soft_glass_chips',
    UiHorizontalStyle.circularFilledAvatars => 'circular_filled_avatars',
    UiHorizontalStyle.editorialMiniCards => 'editorial_mini_cards',
    UiHorizontalStyle.ticketPromoCards => 'ticket_promo_cards',
    UiHorizontalStyle.doubleLayerCards => 'double_layer_cards',
    UiHorizontalStyle.iconTopSquares => 'icon_top_squares',
    UiHorizontalStyle.mixedMediaCards => 'mixed_media_cards',
  };

  String get title => switch (this) {
    UiHorizontalStyle.circleOutline => 'Circular Chips',
    UiHorizontalStyle.roundedTiles => 'Rounded Tiles',
    UiHorizontalStyle.premiumCards => 'Premium Cards',
    UiHorizontalStyle.pillChips => 'Pill Chips',
    UiHorizontalStyle.imageBadgeTiles => 'Image Tiles with Badge',
    UiHorizontalStyle.minimalTiles => 'Minimal Tiles',
    UiHorizontalStyle.gradientCards => 'Gradient Cards',
    UiHorizontalStyle.softGlassChips => 'Soft Glassmorphism Chips',
    UiHorizontalStyle.circularFilledAvatars => 'Circular Filled Avatars',
    UiHorizontalStyle.editorialMiniCards => 'Editorial Mini Cards',
    UiHorizontalStyle.ticketPromoCards => 'Ticket-Style Promo Cards',
    UiHorizontalStyle.doubleLayerCards => 'Double-Layer Cards',
    UiHorizontalStyle.iconTopSquares => 'Icon-Top Compact Squares',
    UiHorizontalStyle.mixedMediaCards => 'Mixed Media Category Cards',
  };

  double get defaultHeight => switch (this) {
    UiHorizontalStyle.circleOutline => 116,
    UiHorizontalStyle.roundedTiles => 116,
    UiHorizontalStyle.premiumCards => 170,
    UiHorizontalStyle.pillChips => 64,
    UiHorizontalStyle.imageBadgeTiles => 158,
    UiHorizontalStyle.minimalTiles => 115,
    UiHorizontalStyle.gradientCards => 135,
    UiHorizontalStyle.softGlassChips => 118,
    UiHorizontalStyle.circularFilledAvatars => 120,
    UiHorizontalStyle.editorialMiniCards => 154,
    UiHorizontalStyle.ticketPromoCards => 160,
    UiHorizontalStyle.doubleLayerCards => 172,
    UiHorizontalStyle.iconTopSquares => 116,
    UiHorizontalStyle.mixedMediaCards => 134,
  };

  double get defaultWidth => switch (this) {
    UiHorizontalStyle.circleOutline => 86,
    UiHorizontalStyle.roundedTiles => 95,
    UiHorizontalStyle.premiumCards => 194,
    UiHorizontalStyle.pillChips => 118,
    UiHorizontalStyle.imageBadgeTiles => 125,
    UiHorizontalStyle.minimalTiles => 98,
    UiHorizontalStyle.gradientCards => 180,
    UiHorizontalStyle.softGlassChips => 100,
    UiHorizontalStyle.circularFilledAvatars => 97,
    UiHorizontalStyle.editorialMiniCards => 120,
    UiHorizontalStyle.ticketPromoCards => 170,
    UiHorizontalStyle.doubleLayerCards => 177,
    UiHorizontalStyle.iconTopSquares => 97,
    UiHorizontalStyle.mixedMediaCards => 218,
  };
}
