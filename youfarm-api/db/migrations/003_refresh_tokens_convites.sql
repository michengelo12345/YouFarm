SET NAMES utf8mb4;

-- Refresh tokens com rotação. Só o hash SHA-256 é armazenado.
-- "familia" agrupa a cadeia de rotações de um login: se um token já usado for
-- reapresentado (possível roubo), a família inteira é revogada.
-- Todas as datas desta tabela são UTC.
CREATE TABLE IF NOT EXISTS refresh_token (
  idRefreshToken    BIGINT       NOT NULL AUTO_INCREMENT,
  usuario_idusuario INT          NOT NULL,
  familia           CHAR(36)     NOT NULL,
  token_hash        CHAR(64)     NOT NULL,
  expira_em         DATETIME     NOT NULL,
  usado_em          DATETIME     NULL,
  revogado_em       DATETIME     NULL,
  criado_em         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ip                VARCHAR(45)  NULL,
  user_agent        VARCHAR(255) NULL,
  PRIMARY KEY (idRefreshToken),
  UNIQUE KEY uq_refresh_token_hash (token_hash),
  KEY idx_refresh_usuario (usuario_idusuario),
  KEY idx_refresh_familia (familia),
  KEY idx_refresh_expira (expira_em),
  CONSTRAINT fk_refresh_usuario FOREIGN KEY (usuario_idusuario)
    REFERENCES usuario (idusuario) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Convites de uso único para vincular novos usuários a uma fazenda existente.
-- Só o hash do código é armazenado. Datas em UTC.
CREATE TABLE IF NOT EXISTS convite_fazenda (
  idConvite         INT      NOT NULL AUTO_INCREMENT,
  Fazenda_idFazenda INT      NOT NULL,
  codigo_hash       CHAR(64) NOT NULL,
  criado_por        INT      NULL,
  usado_por         INT      NULL,
  expira_em         DATETIME NOT NULL,
  usado_em          DATETIME NULL,
  criado_em         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idConvite),
  UNIQUE KEY uq_convite_hash (codigo_hash),
  KEY idx_convite_fazenda (Fazenda_idFazenda),
  CONSTRAINT fk_convite_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_convite_criado_por FOREIGN KEY (criado_por)
    REFERENCES usuario (idusuario) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT fk_convite_usado_por FOREIGN KEY (usado_por)
    REFERENCES usuario (idusuario) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
