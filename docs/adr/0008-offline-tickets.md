# ADR 0008 — O ingresso fica no aparelho, num banco cifrado

**Status:** aceita · **Data:** 24/12/2026

## Contexto

Na porta do show milhares de celulares disputam o mesmo sinal, e no site o QR só abre com internet. Muita gente resolve com um print da tela, que vai para a galeria, para a nuvem e para quem pegar o celular.

O QR do Esgotado é um texto assinado na emissão (Ed25519) que não muda mais. Dá para guardar. Mas quem tiver esse texto entra no lugar da pessoa, então ele não pode ficar solto num arquivo.

## Decisão

- Os ingressos da conta ficam no banco do app: SQLite com **SQLite3MultipleCiphers**, pelo `drift`.
- A chave do banco são 32 bytes sorteados no primeiro uso, guardados no **Keychain** ou no **Keystore**, presos àquele aparelho.
- **A carteira sempre lê do banco.** A internet só atualiza o banco. Com ou sem sinal o caminho é o mesmo, então o caso sem internet não é um desvio que ninguém testa.
- A imagem do QR é desenhada na hora, a partir do texto. Nada vai para a galeria.
- Sair da conta apaga o banco e a chave. Se a chave sumir (celular restaurado de um backup), o app apaga o banco e baixa de novo.

## Alternativas descartadas

| Alternativa | Por que não |
|---|---|
| Só com internet, como no site | É justamente o que falha na porta |
| Carteira da Apple e do Google | Seria o ideal junto com isto. A da Apple pede a conta paga para assinar o passe, e a do Google, uma conta de emissor. Fica no backlog (RFM19) |
| Guardar os ingressos direto no Keychain e no Keystore | Feitos para segredos pequenos: sem busca, sem ordem e sem migração |
| SQLite sem cifra | A cifra do celular protege o aparelho bloqueado, não uma cópia dos arquivos do app. Cifrar custa poucas linhas |
| QR que muda a cada 30 segundos | Acaba com a venda de print, mas muda o backend, a portaria e o e-mail que já leva o QR |

## Consequências

- **Bom:** o ingresso abre em modo avião, e a jornada de teste corta a rede para provar.
- **Bom:** o celular perdido e bloqueado não entrega o QR, nem com os arquivos copiados.
- **Custo:** o app leva o próprio SQLite, em vez de usar o do sistema.
- **Limite:** com o celular desbloqueado na mão, qualquer um abre o ingresso, como em toda carteira.
- **Limite:** o app não impede o print. Mandar o ingresso para quem vai junto é uso normal, e a portaria já resolve o resto: a segunda leitura do mesmo QR é JÁ USADO.

## Nota de 30/12/2026, depois de construir

Duas coisas ficaram diferentes do que está na decisão:

- **Sair esvazia a tabela dos ingressos, e não apaga o banco nem a chave.** O mesmo banco guarda a cidade, a última lista de eventos e as preferências, que não são da conta. O `PRAGMA secure_delete` escreve zeros por cima das linhas apagadas, então o texto do QR não sobra no arquivo.
- **Um login que terminou sozinho não apaga os ingressos.** Isso pode acontecer com a pessoa na fila da porta, e o QR continua valendo. A carteira os mostra com o aviso para entrar de novo. Quem quer tirá-los do aparelho entra e sai.
