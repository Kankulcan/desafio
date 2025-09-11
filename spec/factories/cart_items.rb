FactoryBot.define do
  factory :cart_item do
    association :cart
    association :product
    quantity { 1 }

    trait :multiple_quantity do
      quantity { 3 }
    end

    trait :large_quantity do
      quantity { 10 }
    end
  end
end
