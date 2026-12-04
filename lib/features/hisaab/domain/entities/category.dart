/// Domain model representing an expense or income transaction category.
class Category {
  final int? id;
  final String name;
  final String icon;
  final String color; // hex string e.g. #FF5722
  final String type; // "expense" or "income"
  final int sortOrder;
  final bool isHidden;

  const Category({
    this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
    required this.sortOrder,
    this.isHidden = false,
  });

  Category copyWith({
    int? id,
    String? name,
    String? icon,
    String? color,
    String? type,
    int? sortOrder,
    bool? isHidden,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      type: type ?? this.type,
      sortOrder: sortOrder ?? this.sortOrder,
      isHidden: isHidden ?? this.isHidden,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'icon': icon,
      'color': color,
      'type': type,
      'sort_order': sortOrder,
      'is_hidden': isHidden ? 1 : 0,
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] as int?,
      name: map['name'] as String,
      icon: map['icon'] as String,
      color: map['color'] as String,
      type: map['type'] as String,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      isHidden: (map['is_hidden'] as int?) == 1,
    );
  }
}