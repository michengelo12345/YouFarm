SET NAMES utf8mb4;

-- Catálogo global (Fazenda_idFazenda NULL): disponível para todas as fazendas.
INSERT INTO medicamento (nome, tipo, Fazenda_idFazenda) VALUES
  ('Vacina contra febre aftosa', 'Vacina', NULL),
  ('Vacina contra brucelose', 'Vacina', NULL),
  ('Vacina contra raiva', 'Vacina', NULL),
  ('Vacina clostridiose', 'Vacina', NULL),
  ('Vermífugo', 'Antiparasitário', NULL),
  ('Carrapaticida', 'Antiparasitário', NULL),
  ('Antibiótico', 'Antibiótico', NULL),
  ('Vitaminas e minerais', 'Suplemento', NULL);
