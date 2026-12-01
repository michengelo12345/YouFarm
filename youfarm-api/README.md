# YouFarm API

API REST (Node.js + Express + MySQL) do app YouFarm. O app Flutter conversa só com esta API por HTTPS; as credenciais do banco existem apenas aqui.

## Como subir

1. **Banco**: como root do MySQL, execute `db/setup/create_database_and_users.sql` (troque as senhas antes).
2. **Configuração**: `cp .env.example .env` e preencha. Gere o segredo do JWT com
   `node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"`.
3. **Dependências**: `npm install`
4. **Tabelas**: `npm run migrate` (idempotente; controla o que já foi aplicado em `schema_migrations`). A `003` cria `refresh_token` e `convite_fazenda`; a `004` cria `usuario_fazenda` e preenche o vínculo de quem já tinha fazenda.
5. **Rodar**: `npm start` (ou `npm run dev`). Teste: `GET /health`.

## Autenticação

Todas as respostas de sessão (`register`, `login`, `refresh`) têm o formato:

```json
{ "token": "<JWT>", "refresh_token": "<opaco>", "expiresIn": 900,
  "usuario": { "idusuario": 1, "...": "..." }, "fazenda": { "idFazenda": 1, "...": "..." } }
```

- **Access token (JWT, 15 min):** claims `idusuario` e `Fazenda_idFazenda`. Vai em `Authorization: Bearer <token>`.
- **Refresh token (30 dias):** opaco, guardado no banco só como SHA-256 e **rotacionado a cada uso**. Reapresentar um token já usado revoga a sessão inteira (indício de roubo).
- **Tenant:** o `authMiddleware` confere a assinatura e também o banco (usuário existe e a fazenda do token é a atual). A fazenda **nunca** é lida do corpo, da URL ou da query string: vem só do token (`req.user.fazendaId`).

### Cadastro: três formas

`POST /api/auth/register` com `nome`, `email`, `senha` (8–72 caracteres) e, opcionalmente:

| Corpo | Resultado |
|---|---|
| `"fazenda": { "nome": "...", "endereco": "...", "tamanho": 120.5 }` | Cria a fazenda e vincula o usuário (transação única) |
| `"codigo_convite": "XXXXX-XXXXX"` | Entra numa fazenda existente (convite de uso único, expira em 7 dias) |
| nenhum dos dois | Usuário sem fazenda; crie depois com `POST /api/fazenda` |

Enviar `fazenda` e `codigo_convite` juntos retorna 400. Convites são gerados por quem já está na fazenda: `POST /api/fazenda/convites`.

### Várias fazendas por usuário

Um usuário pode pertencer a várias fazendas (tabela `usuario_fazenda`, migração `004`). A coluna
`usuario.Fazenda_idFazenda` do MER passa a significar **fazenda ativa**: é a que o token carrega e
a que filtra todos os dados.

- `GET /fazendas` lista as fazendas do usuário; `meta.fazenda_ativa` traz o id da ativa.
- `POST /fazenda` cria uma fazenda (limite de 20 por usuário, `FARM_LIMIT`), vincula e **ativa**.
- `POST /fazendas/:id/ativar` troca a ativa. Só vale para fazendas do próprio usuário (outra: 404).
- Criar e ativar devolvem um **novo token**; os tokens antigos deixam de valer na hora (`TOKEN_OUTDATED`).
- A fazenda ativa é **por usuário**, não por aparelho: trocar num dispositivo vale para os demais
  (eles se atualizam na próxima renovação do token).
- Cadastro com `fazenda` ou `codigo_convite` também grava o vínculo.

### Códigos de erro de autenticação (HTTP 401)

| `error.code` | O que o app deve fazer |
|---|---|
| `TOKEN_EXPIRED` | chamar `POST /auth/refresh` e repetir a requisição |
| `TOKEN_OUTDATED` | idem (o vínculo com a fazenda mudou) |
| `INVALID_REFRESH_TOKEN` | enviar o usuário para a tela de login |
| `INVALID_TOKEN`, `UNAUTHENTICATED` | enviar o usuário para a tela de login |

## Rotas (prefixo `/api`; todas, exceto `/auth/*`, exigem `Authorization: Bearer <token>`)

| Recurso | Rotas |
|---|---|
| Auth | `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout`, `POST /auth/logout-all` |
| Usuário | `GET/PUT /usuarios/me`, `PUT /usuarios/me/senha`, `GET /usuarios` (membros da fazenda) |
| Fazenda ativa | `GET/PUT /fazenda`, `POST /fazenda` (cria e ativa), `POST /fazenda/convites` |
| Fazendas do usuário | `GET /fazendas` (lista, com `ativa`), `POST /fazendas/:id/ativar` (troca a ativa) |
| Dashboard | `GET /dashboard` |
| CRUD | `/animais`, `/plantio`, `/financeiro`, `/estoque`, `/medicamentos`, `/maquinas`, `/tarefas`, `/vendas` → `GET /`, `GET /:id`, `POST /`, `PUT /:id`, `DELETE /:id` |
| Vacinação (CarteiraVacinacao) | `GET/POST /vacinacoes`, `GET/PUT/DELETE /vacinacoes/:id`, `GET /vacinacoes/proximas?dias=30`; atalhos `GET/POST /animais/:animalId/vacinacoes` |

Listagens aceitam `?limit=` (máx. 200) e `?offset=`. Filtros: animais (`especie`, `status`), financeiro (`tipo`, `categoria`, `from`, `to`), vacinações (`animal_id`, `medicamento_id`, `from`, `to`), estoque/medicamentos (`tipo`), tarefas (`status`), vendas (`from`, `to`).

Datas: `AAAA-MM-DD`. Data/hora (tarefas): ISO 8601, armazenada e devolvida em UTC (`AAAA-MM-DD HH:MM:SS`).

Erros: `{ "error": { "code": "...", "message": "...", "details": [...] } }`.
