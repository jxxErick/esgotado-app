# ADR 0002 — Pastas de camada direto na raiz de cada serviço

**Status:** aceita · **Data:** 10/12/2026

## Contexto

No projeto anterior (desconfia, um monólito modular) cada módulo tinha as próprias camadas e ainda apareceram pastas que não são camada (`spi/` com 22 classes, `detector/`, `parser/`, `extractor/`) e um `shared/` com 10 subpastas por assunto. A estrutura ficou difícil de navegar.

Pedido do Erick em 10/12/2026: dentro do microsserviço, criar a pasta `repository` e colocar todos os repositories lá, e assim por diante.

## Decisão

- O microsserviço já é o módulo. Na raiz do pacote de cada serviço ficam **só** as pastas de camada: `controller`, `listener`, `service`, `repository`, `client`, `model`, `dto`, `config`, `exception`.
- Cada pasta guarda todas as classes daquele tipo. Subpasta só dentro de `service/`, um nível, para uma família de estratégias.
- As regras viram testes ArchUnit em `architecture-rules/`, usados por todos os serviços ([04-code-standards §2](../04-code-standards.md#2-regras-que-o-build-confere)).

## Consequências

- **Bom:** qualquer pessoa acha qualquer classe pelo tipo; a regra é simples e o build confere sozinho.
- **Custo:** pastas como `service/` ficam com mais arquivos. Os sufixos (`*Service`, `*Strategy`, `*Rule`) mantêm a leitura fácil.
- **Sinal de alerta:** se uma pasta ficar grande demais, o serviço está fazendo coisa demais e deve ser dividido.
