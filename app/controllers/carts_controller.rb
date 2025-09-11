class CartsController < ApplicationController
  before_action :find_or_create_cart, only: [:add_item, :show]
  before_action :find_product, only: [:add_item, :remove_item]

  # POST /cart
  # Adiciona um produto ao carrinho
  def add_item
    quantity = params[:quantity].to_i

    if quantity <= 0
      render json: { error: 'Quantidade deve ser maior que zero' }, status: :bad_request
      return
    end

    cart_item = @cart.cart_items.find_by(product: @product)

    if cart_item
      # Se o produto já existe no carrinho, atualiza a quantidade
      cart_item.quantity += quantity
      cart_item.save!
    else
      # Se o produto não existe, cria um novo item no carrinho
      @cart.cart_items.create!(product: @product, quantity: quantity)
    end

    @cart.update_total_price!
    @cart.touch_interaction!
    session[:cart_id] = @cart.id

    render json: cart_response, status: :ok
  end

  # GET /cart
  # Lista os itens do carrinho atual
  def show
    render json: cart_response, status: :ok
  end

  # DELETE /cart/:product_id
  # Remove um produto do carrinho
  def remove_item
    cart = find_cart_by_session

    if cart.nil?
      render json: { error: 'Carrinho não encontrado' }, status: :not_found
      return
    end

    cart_item = cart.cart_items.find_by(product: @product)

    if cart_item.nil?
      render json: { error: 'Produto não encontrado no carrinho' }, status: :not_found
      return
    end

    cart_item.destroy!
    cart.update_total_price!
    cart.touch_interaction!

    render json: cart_response_for(cart), status: :ok
  end

  private

  def find_or_create_cart
    @cart = find_cart_by_session || Cart.create!(total_price: 0)
  end

  def find_cart_by_session
    return nil unless session[:cart_id]
    Cart.find_by(id: session[:cart_id])
  end

  def find_product
    @product = Product.find_by(id: params[:product_id])

    if @product.nil?
      render json: { error: 'Produto não encontrado' }, status: :not_found
      return
    end
  end

  def cart_response
    cart_response_for(@cart)
  end

  def cart_response_for(cart)
    {
      id: cart.id,
      products: cart.cart_items.includes(:product).map do |item|
        {
          id: item.product.id,
          name: item.product.name,
          quantity: item.quantity,
          unit_price: item.product.price,
          total_price: item.total_price
        }
      end,
      total_price: cart.total_price
    }
  end
end
