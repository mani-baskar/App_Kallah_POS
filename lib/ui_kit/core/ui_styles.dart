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

/// Developer-selected vertical counterparts to the 14 horizontal tile designs.
///
/// Visual style is chosen by the developer in code, never by a POS customer.
/// IDs remain stable for reuse in future Flutter projects.
enum UiVerticalStyle {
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

extension UiVerticalStyleInfo on UiVerticalStyle {
  String get id => switch (this) {
    UiVerticalStyle.circleOutline => 'vertical_circle_outline',
    UiVerticalStyle.roundedTiles => 'vertical_rounded_tiles',
    UiVerticalStyle.premiumCards => 'vertical_premium_cards',
    UiVerticalStyle.pillChips => 'vertical_pill_chips',
    UiVerticalStyle.imageBadgeTiles => 'vertical_image_badge_tiles',
    UiVerticalStyle.minimalTiles => 'vertical_minimal_tiles',
    UiVerticalStyle.gradientCards => 'vertical_gradient_cards',
    UiVerticalStyle.softGlassChips => 'vertical_soft_glass_chips',
    UiVerticalStyle.circularFilledAvatars => 'vertical_circular_filled_avatars',
    UiVerticalStyle.editorialMiniCards => 'vertical_editorial_mini_cards',
    UiVerticalStyle.ticketPromoCards => 'vertical_ticket_promo_cards',
    UiVerticalStyle.doubleLayerCards => 'vertical_double_layer_cards',
    UiVerticalStyle.iconTopSquares => 'vertical_icon_top_squares',
    UiVerticalStyle.mixedMediaCards => 'vertical_mixed_media_cards',
  };

  String get title => switch (this) {
    UiVerticalStyle.circleOutline => 'Circular Outline Stack',
    UiVerticalStyle.roundedTiles => 'Rounded Tiles Stack',
    UiVerticalStyle.premiumCards => 'Premium Cards Stack',
    UiVerticalStyle.pillChips => 'Pill Chips Stack',
    UiVerticalStyle.imageBadgeTiles => 'Image Badge Stack',
    UiVerticalStyle.minimalTiles => 'Minimal Tiles Stack',
    UiVerticalStyle.gradientCards => 'Gradient Cards Stack',
    UiVerticalStyle.softGlassChips => 'Soft Glass Chips Stack',
    UiVerticalStyle.circularFilledAvatars => 'Circular Filled Avatars Stack',
    UiVerticalStyle.editorialMiniCards => 'Editorial Mini Cards Stack',
    UiVerticalStyle.ticketPromoCards => 'Ticket Promo Cards Stack',
    UiVerticalStyle.doubleLayerCards => 'Double-Layer Cards Stack',
    UiVerticalStyle.iconTopSquares => 'Icon-Top Squares Stack',
    UiVerticalStyle.mixedMediaCards => 'Mixed-Media Cards Stack',
  };

  double get defaultItemHeight => switch (this) {
    UiVerticalStyle.circleOutline => 84,
    UiVerticalStyle.roundedTiles => 88,
    UiVerticalStyle.premiumCards => 116,
    UiVerticalStyle.pillChips => 78,
    UiVerticalStyle.imageBadgeTiles => 88,
    UiVerticalStyle.minimalTiles => 82,
    UiVerticalStyle.gradientCards => 92,
    UiVerticalStyle.softGlassChips => 92,
    UiVerticalStyle.circularFilledAvatars => 88,
    UiVerticalStyle.editorialMiniCards => 116,
    UiVerticalStyle.ticketPromoCards => 95,
    UiVerticalStyle.doubleLayerCards => 105,
    UiVerticalStyle.iconTopSquares => 152,
    UiVerticalStyle.mixedMediaCards => 110,
  };
}
