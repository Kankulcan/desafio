class Cart < ApplicationRecord
  has_many :cart_items, dependent: :destroy
  has_many :products, through: :cart_items

  validates_numericality_of :total_price, greater_than_or_equal_to: 0

  before_create :set_last_interaction

  scope :not_abandoned, -> { where(abandoned: false) }
  scope :abandoned, -> { where(abandoned: true) }
  scope :inactive_for, ->(time) { where('last_interaction_at < ?', time) }

  def calculate_total_price
    cart_items.sum(&:total_price)
  end

  def update_total_price!
    update!(total_price: calculate_total_price)
  end

  def touch_interaction!
    update!(last_interaction_at: Time.current)
  end

  def mark_as_abandoned!
    update!(abandoned: true)
  end

  def inactive_for?(duration)
    last_interaction_at < duration.ago
  end

  def self.mark_abandoned_carts!
    not_abandoned.inactive_for(3.hours.ago).update_all(abandoned: true)
  end

  def self.cleanup_old_abandoned_carts!
    abandoned.inactive_for(7.days.ago).destroy_all
  end

  private

  def set_last_interaction
    self.last_interaction_at = Time.current
  end
end
