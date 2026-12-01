SET NAMES utf8mb4;

-- Vínculo muitos-para-muitos: um usuário pode pertencer a várias fazendas.
-- A coluna usuario.Fazenda_idFazenda (do MER) passa a significar "fazenda ATIVA":
-- é a fazenda que o token carrega e que filtra todos os dados. Ela só pode apontar
-- para uma fazenda presente nesta tabela (garantido pela API ao ativar).
CREATE TABLE IF NOT EXISTS usuario_fazenda (
  usuario_idusuario INT      NOT NULL,
  Fazenda_idFazenda INT      NOT NULL,
  criado_em         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (usuario_idusuario, Fazenda_idFazenda),
  KEY idx_uf_fazenda (Fazenda_idFazenda),
  CONSTRAINT fk_uf_usuario FOREIGN KEY (usuario_idusuario)
    REFERENCES usuario (idusuario) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_uf_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Preenche o vínculo para quem já tinha fazenda (idempotente).
INSERT IGNORE INTO usuario_fazenda (usuario_idusuario, Fazenda_idFazenda)
SELECT idusuario, Fazenda_idFazenda FROM usuario WHERE Fazenda_idFazenda IS NOT NULL;
