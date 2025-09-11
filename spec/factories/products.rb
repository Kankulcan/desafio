FactoryBot.define do
  factory :product do
    sequence(:name) { |n| "Product #{n}" }
    price { 19.99 }

    trait :expensive do
      price { 999.99 }
    end

    trait :cheap do
      price { 5.99 }
    end

    trait :free do
      price { 0.0 }
    end
  end
end
