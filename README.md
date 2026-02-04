# SiservAPI

Projeto exemplo de API REST em Delphi (console) usando o framework [Horse](https://github.com/HashLoad/horse).

## Estrutura
- `src/SiservAPI.dpr` – ponto de entrada do servidor.
- `src/URoutes.pas` – registro das rotas (`/ping`, `/v1/hello/:name`, `/v1/echo`, `/depot/...`).
- `src/DMConnec.pas/.dfm` – DataModule FireDAC (conexões Firebird) usado pelas rotas de depósito.
- `boss.json` – dependências para o gerenciador Boss.

## Pré-requisitos
- Delphi 10.4+ (Win32/Win64).
- Boss instalado (`pacote` do Delphi ou via `boss install` do repositório HashLoad).
- Biblioteca `fbclient.dll` acessível no PATH ou junto do executável (para Firebird).

## Como preparar
1. `cd C:\MMSoftwares\SiservAPI`
2. Instale dependências: `boss install`
   - Isso baixa `hashload/horse`, `horse-jhonson` e `horse-cors` em `modules/`.

## Como executar
1. Abra `src\SiservAPI.dpr` no Delphi.
2. Selecione a plataforma (Win32 ou Win64) e compile.
3. Rode o executável gerado. A saída mostrará:
   - `Siserv API ativa em http://localhost:9000`

## Testes rápidos
- `curl http://localhost:9000/ping` → `pong`
- `curl http://localhost:9000/v1/hello/Delphi` → `{ "message": "Olá, Delphi!" }`
- `curl -X POST http://localhost:9000/v1/echo -H "Content-Type: application/json" -d "{\"foo\":123}"`
- `curl http://localhost:9000/depot/contador`
- `curl http://localhost:9000/depot/listarContainer`
- `curl -X POST http://localhost:9000/depot/enderecar -H "Content-Type: application/json" -d "{\"end_rua\":\"A\",\"end_bloco\":\"1\",\"end_nivel\":\"2\",\"nocontainer\":\"ABC123\"}"`

## Personalização
- Edite `THorse.Listen(9000, ...)` em `src/SiservAPI.dpr` para trocar a porta.
- Ajuste parâmetros de conexão (Firebird) no `src/DMConnec.dfm` conforme ambiente.
- Adicione novas rotas em `src/URoutes.pas` seguindo o padrão dos exemplos.
