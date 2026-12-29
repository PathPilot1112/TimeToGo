import 'package:flutter/material.dart';
import '../theme.dart';

class SwipeDeckCard {
  final String title;
  final Widget child;
  const SwipeDeckCard({required this.title, required this.child});
}

/// Floating Apple-glass swipeable card deck overlay (compact bottom sheet / wide side card).
/// Dismissing with X returns cleanly to the uninterrupted map.
class SwipeCardDeck extends StatefulWidget {
  final String headerTitle;
  final String? headerSubtitle;
  final List<SwipeDeckCard> cards;
  final VoidCallback onClose;

  const SwipeCardDeck({
    super.key,
    required this.headerTitle,
    this.headerSubtitle,
    required this.cards,
    required this.onClose,
  });

  @override
  State<SwipeCardDeck> createState() => _SwipeCardDeckState();
}

class _SwipeCardDeckState extends State<SwipeCardDeck> {
  final PageController _pageCtrl = PageController();
  int _index = 0;

  @override
  void didUpdateWidget(covariant SwipeCardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.headerTitle != widget.headerTitle && _index != 0) {
      _index = 0;
      if (_pageCtrl.hasClients) _pageCtrl.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goTo(int next) {
    if (next < 0 || next >= widget.cards.length) return;
    _pageCtrl.animateToPage(
      next,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final isWide = screen.width >= 900;
    final deckHeight = isWide ? screen.height * 0.72 : (screen.height * 0.46).clamp(320.0, 440.0);

    return GlassSurface(
      radius: 28,
      blur: 18,
      tint: Colors.white.withOpacity(0.90),
      borderColor: Colors.white.withOpacity(0.95),
      child: SizedBox(
        width: isWide ? 420 : null,
        height: deckHeight,
        child: Column(
          children: [
            // Header bar + close button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.headerTitle,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: TimeToGoColors.deepNavy,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.headerSubtitle != null && widget.headerSubtitle!.isNotEmpty)
                          Text(
                            widget.headerSubtitle!,
                            style: const TextStyle(fontSize: 11.5, color: TimeToGoColors.slateMuted),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close, size: 19, color: TimeToGoColors.deepNavy),
                  ),
                ],
              ),
            ),

            // Card tab bar + Prev / Next pager
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.cards.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () => _goTo(i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _index == i ? TimeToGoColors.royalBlue : TimeToGoColors.containerBlue,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    widget.cards[i].title,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _index == i ? Colors.white : TimeToGoColors.deepNavy,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                    icon: const Icon(Icons.chevron_left, size: 19),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < widget.cards.length; i++)
                        Container(
                          width: _index == i ? 14 : 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: _index == i ? TimeToGoColors.royalBlue : TimeToGoColors.outline,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _index < widget.cards.length - 1 ? () => _goTo(_index + 1) : null,
                    icon: const Icon(Icons.chevron_right, size: 19),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, color: TimeToGoColors.outline),

            // Horizontally swipeable cards
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                onPageChanged: (i) => setState(() => _index = i),
                children: widget.cards
                    .map(
                      (c) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                        child: c.child,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
