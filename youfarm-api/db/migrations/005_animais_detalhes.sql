SET NAMES utf8mb4;

-- Detalhes do animal exibidos na tela "Detalhes da vaca": peso, data de compra e
-- observações. Todos opcionais (NULL), então os registros existentes continuam válidos.
ALTER TABLE animais
  ADD COLUMN data_compra DATE         NULL AFTER dataNasc,
  ADD COLUMN peso        DECIMAL(7,2) NULL AFTER raca,
  ADD COLUMN observacoes VARCHAR(255) NULL AFTER foto_url,
  ADD CONSTRAINT chk_animais_peso CHECK (peso IS NULL OR peso >= 0);
