# Clientes

## Entidade: Client

`ClientId (Guid PK)`, `Reference (auto: CLI00001…)`, `Name (obrigatório)`, `CpfCnpj? (único)`, `Phone?`, `Email? (único)`, `Address?`, `AddressNumber?`, `AddressComplement?`, `City?`, `State (CHAR 2)`, `PostalCode?`, `Status (1=Ativo 2=Inativo 3=Bloqueado, padrão 1)`, `CreatedAt`, `UpdatedAt`

## Endpoints

`GET/POST /api/clients` · `GET/PUT/DELETE /api/clients/{id}` · `GET /api/clients?search=&status=&paraVenda=&limit=&offset=` · `GET /api/clients/{id}/summary`

## Regras

- `Name` obrigatório; `CpfCnpj` e `Email` únicos (banco retorna erro em duplicata)
- `Reference` gerada por sequence no banco; não enviar no POST
- `UpdatedAt` atualizado automaticamente; exclusão física
- Vínculo com `sale.client_id` opcional; `ON DELETE SET NULL`
- Sem validação de formato CPF/CNPJ no backend (só unicidade)
- Status: **Inativo** some da busca do PDV (`paraVenda=true`), mas mantém o histórico e pode ser reativado; **Bloqueado** aparece (o app avisa) e a venda é recusada (409 `client_blocked`)
- Resumo: total comprado, compras, ticket médio, última compra e `aReceber` (soma das contas a receber em aberto vinculadas ao cliente; contas antigas sem cliente não entram)

## Frontend

Menu: `Cadastros → Clientes`. Grid: Cód., Nome, CPF/CNPJ, Telefone, E-mail, Cidade, Status. Busca client-side normalizada (sem acento, case-insensitive, múltiplos termos). Paginação 50/página. Atalhos: F1 (novo), F5 (recarregar), Enter (salvar), Esc (cancelar). Formulário único criação/edição controlado por `IsEdit`.

## Migration relevante

`006_clients.sql`: `ALTER TABLE sale ADD COLUMN IF NOT EXISTS client_id UUID REFERENCES client(client_id) ON DELETE SET NULL;`
