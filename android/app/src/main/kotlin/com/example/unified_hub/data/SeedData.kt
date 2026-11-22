package com.example.unified_hub.data

data class SeedCategory(
    val name: String,
    val icon: String,
    val color: String, // Hex string e.g. #FF5722
    val type: String, // "expense" or "income"
    val sortOrder: Int
)

object SeedData {
    val expenseCategories = listOf(
        SeedCategory("Food", "restaurant", "#FF5722", "expense", 1),
        SeedCategory("Transportation", "directions_bus", "#2196F3", "expense", 2),
        SeedCategory("Shopping", "shopping_bag", "#E91E63", "expense", 3),
        SeedCategory("Bills", "receipt_long", "#9C27B0", "expense", 4),
        SeedCategory("Recharge", "phone_android", "#00BCD4", "expense", 5),
        SeedCategory("Health", "medical_services", "#4CAF50", "expense", 6),
        SeedCategory("Education", "school", "#3F51B5", "expense", 7),
        SeedCategory("Entertainment", "movie", "#FF9800", "expense", 8),
        SeedCategory("Clothing", "checkroom", "#F06292", "expense", 9),
        SeedCategory("Electronics", "devices", "#607D8B", "expense", 10),
        SeedCategory("Home", "home", "#795548", "expense", 11),
        SeedCategory("Insurance", "security", "#009688", "expense", 12),
        SeedCategory("Social", "people", "#673AB7", "expense", 13),
        SeedCategory("Sport", "fitness_center", "#8BC34A", "expense", 14),
        SeedCategory("Tax", "account_balance", "#FF5252", "expense", 15),
        SeedCategory("Transfer", "swap_horiz", "#546E7A", "expense", 16),
        SeedCategory("Other", "category", "#9E9E9E", "expense", 17)
    )

    val incomeCategories = listOf(
        SeedCategory("Salary", "payments", "#4CAF50", "income", 1),
        SeedCategory("Stipend", "account_balance_wallet", "#8BC34A", "income", 2),
        SeedCategory("Pocket Money", "savings", "#00BCD4", "income", 3),
        SeedCategory("Refunds", "replay", "#009688", "income", 4),
        SeedCategory("Rental", "real_estate_agent", "#3F51B5", "income", 5),
        SeedCategory("Sale", "storefront", "#FF9800", "income", 6),
        SeedCategory("Awards", "military_tech", "#FFC107", "income", 7),
        SeedCategory("Grants", "volunteer_activism", "#9C27B0", "income", 8),
        SeedCategory("Coupons", "loyalty", "#E91E63", "income", 9),
        SeedCategory("IPO", "trending_up", "#2196F3", "income", 10),
        SeedCategory("Other", "more_horiz", "#9E9E9E", "income", 11)
    )
}
