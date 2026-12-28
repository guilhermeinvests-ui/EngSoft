# EngSoft

Projeto da disciplina de Engenharia de Software (2018): um gerenciador de
usuários e cargos, com CRUD completo de usuários (nome, CPF, data de
nascimento, sexo e cargo) e de cargos.

## Stack (original, preservada)

- **Backend:** Play Framework 1.4.5 (Java 8), JPA/Hibernate
- **Banco:** H2 em memória (`db.default=mem` em `conf/application.conf`) —
  começa vazio e os dados resetam a cada restart, como no projeto original
- **Frontend:** AngularJS + Bootstrap em `public/`, servido pelo próprio Play
  na mesma origem

## Como rodar

Um comando sobe tudo (backend + frontend):

```bash
docker compose up --build
```

Depois abra <http://localhost:9000>.

Para usar outra porta no host: `HTTP_PORT=8080 docker compose up --build`.
O `APPLICATION_SECRET` do Play vem da variável de ambiente de mesmo nome;
o compose traz um valor padrão só para desenvolvimento local — sobrescreva
no shell ou num `.env` para qualquer uso real.

## Endpoints

Parâmetros vão como query string, do jeito que o frontend AngularJS envia
(`public/js/services/`).

| Método | Rota                    | Descrição                                  |
|--------|-------------------------|--------------------------------------------|
| GET    | `/`                     | Aplicação AngularJS                        |
| GET    | `/usuarios`             | Lista usuários (JSON)                      |
| GET    | `/usuarios/{id}`        | Um usuário (JSON)                          |
| POST   | `/usuarios`             | Cria usuário (`nome`, `cpf`, `dataNascimento`, `sexo`, `cargo`); CPF duplicado retorna 500 com mensagem. O cargo é criado se não existir |
| PUT    | `/usuarios/edit/{id}`   | Edita usuário (`nome`, `cpf`, `dataNascimento`, `cargo`) |
| PUT    | `/usuarios/delete`      | Exclusão lógica por `cpf` (`removido=true`) |
| GET    | `/cargos`               | Lista cargos (JSON)                        |
| GET    | `/cargos/{id}`          | Um cargo (JSON)                            |
| POST   | `/cargos`               | Cria cargo (`cargo` = nome); nome repetido retorna o existente |
| PUT    | `/cargos/edit/{id}`     | Renomeia cargo (`cargo` = novo nome)       |

Não há rota de exclusão de cargo no projeto original.

## Testes

```bash
docker compose build
docker compose run --rm app auto-test
```

Roda os testes Java (`test/BasicTest.java`, `test/ApplicationTest.java` e
`test/CrudTest.java`, que cobre o CRUD de usuários/cargos) pelo testrunner
do Play. O teste Selenium antigo (`test/Application.test.html`) é reportado
como skipped: ele depende do runner HtmlUnit da época, e a asserção dele
(página inicial sem erro) já é coberta pelo `ApplicationTest`.

Sem Docker, com JDK 8 e Play 1.4.5 instalados:
`PLAY_HOME=/opt/play-1.4.5 sh scripts/play.sh auto-test`
(também aceita `run`, `dev` e `test`).

## Notas da revival (2026)

Mudanças mínimas para o projeto voltar a rodar hoje, sem modernizar a stack:

- `Dockerfile` + `docker-compose.yml`: imagem `eclipse-temurin:8-jdk-jammy`
  com o Play 1.4.5 oficial (checksum fixado no Dockerfile).
- `scripts/play.sh`: o launcher `play` original é um script Python 2, que não
  existe mais nas imagens atuais; o script reproduz o comando `java` que ele
  montava e sobe o servidor direto (`play.server.Server`), nos modos
  `run` (prod), `dev`, `test` e `auto-test`.
- `conf/application.conf`: `application.secret` agora vem de
  `${APPLICATION_SECRET}` (o segredo antigo estava commitado) e
  `%prod.jpa.ddl=update` foi adicionado — sem isso o Play não cria as
  tabelas do H2 em modo prod.
- `.gitignore`/`.dockerignore` próprios para Play 1.x.
- Testes funcionais de CRUD adicionados (`test/CrudTest.java`).
- O `Dockerfile` remove CRLF de `scripts/play.sh` no build, então um
  checkout no Windows com `autocrlf` não quebra mais o entrypoint.
- Rodapé corrigido: a barra fixa tinha `width: 61vw` (só alinhava com o
  `.container` do Bootstrap num tamanho de janela); agora ela acompanha a
  largura do container em cada breakpoint (750/970/1170px, fluida abaixo
  de 768px), e o `<h5>` do crédito fecha com `</h5>` (era `</h1>`).

Limpeza opcional, não feita para manter o diff revisável: `tmp/`,
`eclipse/`, `documentation/` e `EngSoft/README.md` são artefatos versionados
da época (bytecode compilado, arquivos do Eclipse) e podem ser removidos do
repositório num PR separado.
