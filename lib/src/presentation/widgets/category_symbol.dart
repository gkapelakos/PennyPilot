import 'package:flutter/material.dart';

(IconData, Color) categorySymbol(String name, {bool income = false}) {
  if (income) return (Icons.south_west_rounded, const Color(0xff9ce5b7));
  final lower = name.toLowerCase();
  if (lower.contains('grocer')) {
    return (Icons.local_grocery_store_outlined, const Color(0xffc7e898));
  }
  if (lower.contains('food') || lower.contains('dining')) {
    return (Icons.restaurant_rounded, const Color(0xffffb68c));
  }
  if (lower.contains('transport')) {
    return (Icons.directions_bus_outlined, const Color(0xffaddaef));
  }
  if (lower.contains('shop')) {
    return (Icons.local_mall_outlined, const Color(0xffddc5f8));
  }
  if (lower.contains('travel')) {
    return (Icons.flight_rounded, const Color(0xffa4ded6));
  }
  if (lower.contains('health')) {
    return (Icons.favorite_border_rounded, const Color(0xffffb7c1));
  }
  if (lower.contains('entertain')) {
    return (Icons.movie_outlined, const Color(0xffffd78d));
  }
  if (lower.contains('utilit')) {
    return (Icons.bolt_rounded, const Color(0xfff4df85));
  }
  if (lower.contains('hous')) {
    return (Icons.home_outlined, const Color(0xffaebfef));
  }
  return (Icons.sell_outlined, const Color(0xffd0dbd9));
}

class CategorySymbol extends StatelessWidget {
  final String category;
  final bool income;
  const CategorySymbol(this.category, {super.key, this.income = false});
  @override
  Widget build(BuildContext context) {
    final (icon, color) = categorySymbol(category, income: income);
    return Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: const Color(0xff17342b), size: 21));
  }
}
