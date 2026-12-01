SET NAMES utf8mb4;

-- 1. fazenda
CREATE TABLE IF NOT EXISTS fazenda (
  idFazenda    INT           NOT NULL AUTO_INCREMENT,
  nome         VARCHAR(100)  NOT NULL,
  endereco     VARCHAR(150)  NULL,
  tamanho      DECIMAL(10,2) NULL,
  data_criacao DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idFazenda),
  CONSTRAINT chk_fazenda_tamanho CHECK (tamanho IS NULL OR tamanho >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. usuario (pertence a uma fazenda; NULL até criar a primeira)
CREATE TABLE IF NOT EXISTS usuario (
  idusuario         INT          NOT NULL AUTO_INCREMENT,
  nome              VARCHAR(100) NOT NULL,
  funcao            VARCHAR(45)  NULL,
  email             VARCHAR(120) NOT NULL,
  datanasc          DATE         NULL,
  telefone          VARCHAR(20)  NULL,
  senha_hash        VARCHAR(255) NOT NULL,
  foto_url          VARCHAR(255) NULL,
  Fazenda_idFazenda INT          NULL,
  PRIMARY KEY (idusuario),
  UNIQUE KEY uq_usuario_email (email),
  KEY idx_usuario_fazenda (Fazenda_idFazenda),
  CONSTRAINT fk_usuario_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. medicamento (Fazenda_idFazenda NULL = catálogo global, visível a todas as fazendas)
CREATE TABLE IF NOT EXISTS medicamento (
  idMedicamento     INT         NOT NULL AUTO_INCREMENT,
  nome              VARCHAR(45) NOT NULL,
  tipo              VARCHAR(45) NULL,
  Fazenda_idFazenda INT         NULL,
  PRIMARY KEY (idMedicamento),
  KEY idx_medicamento_fazenda (Fazenda_idFazenda),
  CONSTRAINT fk_medicamento_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. animais
CREATE TABLE IF NOT EXISTS animais (
  id                INT          NOT NULL AUTO_INCREMENT,
  nome              VARCHAR(45)  NOT NULL,
  especie           VARCHAR(45)  NOT NULL,
  dataNasc          DATE         NULL,
  raca              VARCHAR(45)  NULL,
  status            ENUM('Saudável','Doente','Em tratamento','Vendido','Falecido')
                    NOT NULL DEFAULT 'Saudável',
  foto_url          VARCHAR(255) NULL,
  Fazenda_idFazenda INT          NOT NULL,
  PRIMARY KEY (id),
  KEY idx_animais_fazenda (Fazenda_idFazenda, especie),
  CONSTRAINT fk_animais_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. plantio
CREATE TABLE IF NOT EXISTS plantio (
  idPlantio         INT           NOT NULL AUTO_INCREMENT,
  nome_cultura      VARCHAR(45)   NOT NULL,
  area              DECIMAL(10,2) NULL,
  data_plantio      DATE          NULL,
  data_colheita     DATE          NULL,
  foto_url          VARCHAR(255)  NULL,
  Fazenda_idFazenda INT           NOT NULL,
  PRIMARY KEY (idPlantio),
  KEY idx_plantio_fazenda (Fazenda_idFazenda, data_plantio),
  CONSTRAINT fk_plantio_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_plantio_area CHECK (area IS NULL OR area >= 0),
  CONSTRAINT chk_plantio_datas CHECK (data_colheita IS NULL OR data_plantio IS NULL OR data_colheita >= data_plantio)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. financeiro
CREATE TABLE IF NOT EXISTS financeiro (
  idFinanceiro      INT           NOT NULL AUTO_INCREMENT,
  tipo              ENUM('Receita','Despesa') NOT NULL,
  descricao         VARCHAR(150)  NOT NULL,
  categoria         VARCHAR(60)   NULL,
  valor             DECIMAL(12,2) NOT NULL,
  data              DATE          NOT NULL,
  Fazenda_idFazenda INT           NOT NULL,
  usuario_idusuario INT           NULL,
  PRIMARY KEY (idFinanceiro),
  KEY idx_financeiro_fazenda_data (Fazenda_idFazenda, data),
  KEY idx_financeiro_usuario (usuario_idusuario),
  CONSTRAINT fk_financeiro_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_financeiro_usuario FOREIGN KEY (usuario_idusuario)
    REFERENCES usuario (idusuario) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT chk_financeiro_valor CHECK (valor >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. carteira_vacinacao (o vínculo com a fazenda é feito via animais)
CREATE TABLE IF NOT EXISTS carteira_vacinacao (
  idCarteira_vacinacao      INT          NOT NULL AUTO_INCREMENT,
  Animais_id                INT          NOT NULL,
  Medicamento_idMedicamento INT          NOT NULL,
  data_aplicacao            DATE         NOT NULL,
  proxima_dose              DATE         NULL,
  observacoes               VARCHAR(255) NULL,
  PRIMARY KEY (idCarteira_vacinacao),
  KEY idx_cv_animal (Animais_id, data_aplicacao),
  KEY idx_cv_medicamento (Medicamento_idMedicamento),
  KEY idx_cv_proxima_dose (proxima_dose),
  CONSTRAINT fk_cv_animais FOREIGN KEY (Animais_id)
    REFERENCES animais (id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_cv_medicamento FOREIGN KEY (Medicamento_idMedicamento)
    REFERENCES medicamento (idMedicamento) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_cv_datas CHECK (proxima_dose IS NULL OR proxima_dose >= data_aplicacao)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. estoque
CREATE TABLE IF NOT EXISTS estoque (
  idestoque         INT           NOT NULL AUTO_INCREMENT,
  nome_item         VARCHAR(45)   NOT NULL,
  tipo              VARCHAR(45)   NULL,
  quantidade        DECIMAL(10,2) NOT NULL DEFAULT 0,
  unidade           VARCHAR(20)   NULL,
  Fazenda_idFazenda INT           NOT NULL,
  PRIMARY KEY (idestoque),
  KEY idx_estoque_fazenda (Fazenda_idFazenda),
  CONSTRAINT fk_estoque_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_estoque_quantidade CHECK (quantidade >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. maquinas
CREATE TABLE IF NOT EXISTS maquinas (
  idMaquinas        INT          NOT NULL AUTO_INCREMENT,
  nome              VARCHAR(45)  NOT NULL,
  combustivel       VARCHAR(45)  NULL,
  pecas_reposicao   VARCHAR(255) NULL,
  ferramentas       VARCHAR(255) NULL,
  Fazenda_idFazenda INT          NOT NULL,
  PRIMARY KEY (idMaquinas),
  KEY idx_maquinas_fazenda (Fazenda_idFazenda),
  CONSTRAINT fk_maquinas_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 10. tarefa (datas em UTC)
CREATE TABLE IF NOT EXISTS tarefa (
  idtarefas         INT          NOT NULL AUTO_INCREMENT,
  titulo            VARCHAR(100) NOT NULL,
  descricao         TEXT         NULL,
  data_inicio       DATETIME     NULL,
  data_fim          DATETIME     NULL,
  status            ENUM('Pendente','Em andamento','Concluída','Cancelada')
                    NOT NULL DEFAULT 'Pendente',
  Fazenda_idFazenda INT          NOT NULL,
  usuario_idusuario INT          NULL,
  PRIMARY KEY (idtarefas),
  KEY idx_tarefa_fazenda (Fazenda_idFazenda, status),
  KEY idx_tarefa_usuario (usuario_idusuario),
  CONSTRAINT fk_tarefa_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_tarefa_usuario FOREIGN KEY (usuario_idusuario)
    REFERENCES usuario (idusuario) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT chk_tarefa_datas CHECK (data_fim IS NULL OR data_inicio IS NULL OR data_fim >= data_inicio)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 11. vendas
CREATE TABLE IF NOT EXISTS vendas (
  idvendas          INT           NOT NULL AUTO_INCREMENT,
  produto           VARCHAR(100)  NOT NULL,
  quantidade        DECIMAL(10,2) NOT NULL,
  valor             DECIMAL(12,2) NOT NULL,
  data              DATE          NOT NULL,
  Fazenda_idFazenda INT           NOT NULL,
  PRIMARY KEY (idvendas),
  KEY idx_vendas_fazenda_data (Fazenda_idFazenda, data),
  CONSTRAINT fk_vendas_fazenda FOREIGN KEY (Fazenda_idFazenda)
    REFERENCES fazenda (idFazenda) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_vendas_valores CHECK (quantidade >= 0 AND valor >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
