require 'rails_helper'

RSpec.describe Cart, type: :model do
  describe 'associations' do
    it 'has many cart_items with dependent destroy' do
      cart = Cart.new
      expect(cart).to respond_to(:cart_items)
      # Test dependent destroy through reflection
      association = Cart.reflect_on_association(:cart_items)
      expect(association.options[:dependent]).to eq(:destroy)
    end

    it 'has many products through cart_items' do
      cart = Cart.new
      expect(cart).to respond_to(:products)
      # Test through association
      association = Cart.reflect_on_association(:products)
      expect(association.options[:through]).to eq(:cart_items)
    end
  end

  describe 'validations' do

    it 'validates numericality of total_price' do
      cart = described_class.new(total_price: -1)
      expect(cart.valid?).to be_falsey
      expect(cart.errors[:total_price]).to include("must be greater than or equal to 0")
    end

    it 'allows zero total_price' do
      cart = described_class.new(total_price: 0)
      expect(cart.valid?).to be_truthy
    end

    it 'allows positive total_price' do
      cart = described_class.new(total_price: 100.50)
      expect(cart.valid?).to be_truthy
    end
  end

  describe 'scopes' do
    let!(:active_cart) { Cart.create!(total_price: 0, abandoned: false, last_interaction_at: Time.current) }
    let!(:abandoned_cart) { Cart.create!(total_price: 0, abandoned: true, last_interaction_at: 4.hours.ago) }

    describe '.not_abandoned' do
      it 'returns only non-abandoned carts' do
        expect(Cart.not_abandoned).to include(active_cart)
        expect(Cart.not_abandoned).not_to include(abandoned_cart)
      end
    end

    describe '.abandoned' do
      it 'returns only abandoned carts' do
        expect(Cart.abandoned).to include(abandoned_cart)
        expect(Cart.abandoned).not_to include(active_cart)
      end
    end

    describe '.inactive_for' do
      let!(:old_cart) { Cart.create!(total_price: 0, last_interaction_at: 5.hours.ago) }
      let!(:recent_cart) { Cart.create!(total_price: 0, last_interaction_at: 1.hour.ago) }

      it 'returns carts inactive for specified time' do
        inactive_carts = Cart.inactive_for(3.hours.ago)
        expect(inactive_carts).to include(old_cart)
        expect(inactive_carts).not_to include(recent_cart)
      end
    end
  end

  describe 'callbacks' do
    describe 'before_create' do
      it 'sets last_interaction_at on creation' do
        cart = Cart.new(total_price: 0)
        expect { cart.save! }.to change { cart.last_interaction_at }.from(nil)
        expect(cart.last_interaction_at).to be_within(1.second).of(Time.current)
      end
    end
  end

  describe '#calculate_total_price' do
    let(:cart) { Cart.create!(total_price: 0) }
    let(:product1) { Product.create!(name: "Test Product 1", price: 10.99) }
    let(:product2) { Product.create!(name: "Test Product 2", price: 25.50) }

    context 'with no items' do
      it 'returns 0' do
        expect(cart.calculate_total_price).to eq(0)
      end
    end

    context 'with cart items' do
      before do
        CartItem.create!(cart: cart, product: product1, quantity: 2) # 21.98
        CartItem.create!(cart: cart, product: product2, quantity: 1) # 25.50
      end

      it 'calculates total price correctly' do
        expected_total = (10.99 * 2) + (25.50 * 1)
        expect(cart.calculate_total_price).to eq(expected_total)
      end
    end
  end

  describe '#update_total_price!' do
    let(:cart) { Cart.create!(total_price: 0) }
    let(:product) { Product.create!(name: "Test Product", price: 15.99) }

    it 'updates the total_price based on cart items' do
      CartItem.create!(cart: cart, product: product, quantity: 3)

      expect { cart.update_total_price! }.to change { cart.total_price }.from(0).to(47.97)
    end

    it 'persists the change to database' do
      CartItem.create!(cart: cart, product: product, quantity: 2)
      cart.update_total_price!

      expect(cart.reload.total_price).to eq(31.98)
    end
  end

  describe '#touch_interaction!' do
    let(:cart) { Cart.create!(total_price: 0, last_interaction_at: 2.hours.ago) }

    it 'updates last_interaction_at to current time' do
      old_time = cart.last_interaction_at
      cart.touch_interaction!

      expect(cart.reload.last_interaction_at).to be > old_time
      expect(cart.last_interaction_at).to be_within(1.second).of(Time.current)
    end
  end

  describe '#mark_as_abandoned!' do
    let(:cart) { Cart.create!(total_price: 0, abandoned: false) }

    it 'marks the cart as abandoned' do
      expect { cart.mark_as_abandoned! }.to change { cart.abandoned }.from(false).to(true)
    end

    it 'persists the change to database' do
      cart.mark_as_abandoned!
      expect(cart.reload.abandoned).to be true
    end
  end

  describe '#inactive_for?' do
    let(:cart) { Cart.create!(total_price: 0) }

    context 'when cart is inactive for specified duration' do
      before { cart.update!(last_interaction_at: 5.hours.ago) }

      it 'returns true' do
        expect(cart.inactive_for?(3.hours)).to be true
      end
    end

    context 'when cart is not inactive for specified duration' do
      before { cart.update!(last_interaction_at: 1.hour.ago) }

      it 'returns false' do
        expect(cart.inactive_for?(3.hours)).to be false
      end
    end
  end

  describe '.mark_abandoned_carts!' do
    let!(:active_cart) { Cart.create!(total_price: 0, last_interaction_at: 1.hour.ago) }
    let!(:inactive_cart1) { Cart.create!(total_price: 0, last_interaction_at: 4.hours.ago) }
    let!(:inactive_cart2) { Cart.create!(total_price: 0, last_interaction_at: 5.hours.ago) }
    let!(:already_abandoned) { Cart.create!(total_price: 0, abandoned: true, last_interaction_at: 6.hours.ago) }

    it 'marks inactive carts as abandoned' do
      expect { Cart.mark_abandoned_carts! }.to change { Cart.abandoned.count }.by(2)

      expect(active_cart.reload.abandoned).to be false
      expect(inactive_cart1.reload.abandoned).to be true
      expect(inactive_cart2.reload.abandoned).to be true
      expect(already_abandoned.reload.abandoned).to be true
    end

    it 'returns the number of carts marked as abandoned' do
      result = Cart.mark_abandoned_carts!
      expect(result).to eq(2)
    end
  end

  describe '.cleanup_old_abandoned_carts!' do
    let!(:recent_abandoned) { Cart.create!(total_price: 0, abandoned: true, last_interaction_at: 3.days.ago) }
    let!(:old_abandoned1) { Cart.create!(total_price: 0, abandoned: true, last_interaction_at: 8.days.ago) }
    let!(:old_abandoned2) { Cart.create!(total_price: 0, abandoned: true, last_interaction_at: 10.days.ago) }
    let!(:active_cart) { Cart.create!(total_price: 0, last_interaction_at: 1.hour.ago) }

    it 'removes old abandoned carts' do
      expect { Cart.cleanup_old_abandoned_carts! }.to change { Cart.count }.by(-2)

      expect(Cart.exists?(recent_abandoned.id)).to be true
      expect(Cart.exists?(active_cart.id)).to be true
      expect(Cart.exists?(old_abandoned1.id)).to be false
      expect(Cart.exists?(old_abandoned2.id)).to be false
    end

    it 'returns the number of carts removed' do
      result = Cart.cleanup_old_abandoned_carts!
      expect(result).to eq(2)
    end
  end

  # Testes existentes mantidos para compatibilidade
  describe 'mark_as_abandoned' do
    let(:shopping_cart) do
      cart = Cart.create!(total_price: 0)
      product1 = Product.create!(name: "Test Product 1", price: 10.99)
      product2 = Product.create!(name: "Test Product 2", price: 25.50)
      CartItem.create!(cart: cart, product: product1, quantity: 2)
      CartItem.create!(cart: cart, product: product2, quantity: 1)
      cart.update_total_price!
      cart
    end

    it 'marks the shopping cart as abandoned if inactive for a certain time' do
      shopping_cart.update(last_interaction_at: 3.hours.ago)
      expect { shopping_cart.mark_as_abandoned! }.to change { shopping_cart.abandoned? }.from(false).to(true)
    end
  end

  describe 'remove_if_abandoned' do
    let(:shopping_cart) do
      cart = Cart.create!(total_price: 0, last_interaction_at: 7.days.ago)
      product1 = Product.create!(name: "Test Product 1", price: 10.99)
      CartItem.create!(cart: cart, product: product1, quantity: 1)
      cart.update_total_price!
      cart
    end

    it 'removes the shopping cart if abandoned for a certain time' do
      shopping_cart.mark_as_abandoned!
      expect { shopping_cart.destroy! }.to change { Cart.count }.by(-1)
    end
  end
end
