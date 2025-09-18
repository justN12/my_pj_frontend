class ApiConfig {
  static const String baseUrl = "http://10.2.245.144/project/";

  static const String register = "register_user.php";
  static const String login = "user_login.php";
  static const String updateStation = "update_station.php";
  static const String restaurantLogin = "restaurant_login.php";
  static const String registerRestaurant = "register_restaurant.php";
  static const String organizationLogin = 'organization_login.php';
  static const String registerOrganization = "register_organization.php";
  static const String restaurantsPost = "restaurants_post.php";
  static const String getRestaurantInfo = "get_restaurant_info.php";
  static const String getRestaurantPosts = "restaurant_post_foods.php";
  static const String getChatUser = "chat_user.php";
  static const String getUser = "getUser.php";
  static const String getRestaurants = "getRestaurants.php";
  static const String getFoodTypes = "food_types.php";
  static const String foodType = "food_type.php";
  static const String postImg = "post_img.php";
  static const String basket = "basket.php";
  static const String basketAdd = "basket_add.php";
  static const String restaurantUpdateFoods = "restaurant_update_foods.php";
  static const String orderUser = "order_user.php";
  static const String getOrganizations = "getOrganizations.php";
  static const String orderOrganizations = "order_organizations.php";
  static const String chatOrganization = "chat_organization.php";

  static Map<String, String> headers = {
    "Content-Type": "application/json; charset=UTF-8",
    "Accept": "application/json",
  };
}
