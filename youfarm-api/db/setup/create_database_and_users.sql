-- Execute UMA vez como administrador do MySQL (root).
-- Troque as senhas e, em produção, troque '%' pelo IP do servidor da API. (Para desenvolvimento local, as contas usam 127.0.0.1)
-- Em produção, acrescente REQUIRE SSL em cada CREATE USER e use DB_SSL=true no .env.

CREATE DATABASE IF NOT EXISTS youfarm
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS 'youfarm_migrator'@'127.0.0.1'
    IDENTIFIED BY 'PasswordSenha12345678';

GRANT CREATE, ALTER, DROP, INDEX, REFERENCES,
    SELECT, INSERT, UPDATE, DELETE
    ON youfarm.*
    TO 'youfarm_migrator'@'127.0.0.1';

CREATE USER IF NOT EXISTS 'youfarm_app'@'127.0.0.1'
    IDENTIFIED BY 'SenhaPassword12345678';

GRANT SELECT, INSERT, UPDATE, DELETE
    ON youfarm.*
    TO 'youfarm_app'@'127.0.0.1';

FLUSH PRIVILEGES;