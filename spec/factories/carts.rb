FactoryBot.define do
  factory :cart do
    total_price { 0.0 }
    abandoned { false }
    last_interaction_at { Time.current }

    trait :with_products do
      after(:create) do |cart|
        product1 = create(:product, name: "Test Product 1", price: 10.99)
        product2 = create(:product, name: "Test Product 2", price: 25.50)

        create(:cart_item, cart: cart, product: product1, quantity: 2)
        create(:cart_item, cart: cart, product: product2, quantity: 1)

        cart.update_total_price!
      end
    end

    trait :abandoned do
      abandoned { true }
      last_interaction_at { 4.hours.ago }
    end

    trait :old_abandoned do
      abandoned { true }
      last_interaction_at { 8.days.ago }
    end

    factory :shopping_cart, aliases: [:cart_with_items] do
      with_products
    end
  end
end
