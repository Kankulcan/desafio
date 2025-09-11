class CartCleanupJob < ApplicationJob
  queue_as :default

  def perform
    Rails.logger.info "Iniciando limpeza de carrinhos abandonados..."

    # Marcar carrinhos como abandonados após 3 horas de inatividade
    abandoned_count = Cart.mark_abandoned_carts!
    Rails.logger.info "Marcados #{abandoned_count} carrinhos como abandonados"

    # Remover carrinhos abandonados há mais de 7 dias
    removed_count = Cart.cleanup_old_abandoned_carts!
    Rails.logger.info "Removidos #{removed_count} carrinhos abandonados antigos"

    Rails.logger.info "Limpeza de carrinhos concluída"
  end
end
