require 'sidekiq'
require 'sidekiq-scheduler'

Sidekiq.configure_server do |config|
  config.on(:startup) do
    # Configurar jobs recorrentes
    Sidekiq.set_schedule('cart_cleanup', {
      'class' => 'CartCleanupJob',
      'cron' => '0 */1 * * *', # A cada hora
      'description' => 'Limpeza de carrinhos abandonados'
    })
  end
end
