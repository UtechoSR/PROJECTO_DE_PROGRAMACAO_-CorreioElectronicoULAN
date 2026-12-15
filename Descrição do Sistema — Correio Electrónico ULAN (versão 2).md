# Descrição do Sistema — Correio Electrónico ULAN (versão 2)

Dec 15, 2026 · @Utecho Simão Raúl

## 1. Visão geral

O Correio ULAN, da Universidade Lueji A'nkonde (ULAN), é um sistema de correio electrónico institucional **autónomo**, desenvolvido em Ruby como trabalho académico. Gere contas de vários perfis (alunos, professores, secretaria e outros funcionários), entrega mensagens internamente entre elas e oferece uma interface web com a identidade visual da ULAN.

O sistema **não depende de serviços externos** para entregar mensagens: estas são guardadas numa base de dados local. O servidor pode ser acedido neste computador e por outros dispositivos na mesma rede local; após a instalação, o correio interno funciona sem Internet. Os endereços `@alunos.ulan.ao`, `@professores.ulan.ao` e `@secretaria.ulan.ao` são identidades internas do sistema. Não correspondem a domínios registados na Internet.

É uma prova de conceito funcional, não um serviço de e-mail em produção.

## 2. Objectivos e critérios de sucesso

O objectivo é demonstrar, numa apresentação sem dependência de Internet, a gestão completa de uma caixa de correio por vários tipos de utilizador.

**Objectivos**

- Gerir contas institucionais de vários perfis, cada um com o seu domínio de exibição.
- Permitir que novos utilizadores criem contas de Aluno sem conceder privilégios administrativos.
- Enviar, receber, ler, organizar e eliminar mensagens entre contas.
- Aplicar permissões diferentes por perfil, incluindo listas de distribuição.
- Apresentar uma interface web com identidade visual ULAN.
- Demonstrar compreensão de como o e-mail real funciona (SMTP, DNS/MX, IMAP/POP3) e das diferenças para o protótipo.

**Critérios de sucesso**

- Um aluno envia uma mensagem a um professor, que a recebe, lê e responde, tudo em localhost.
- A secretaria envia uma mensagem a uma lista de turma e todos os membros a recebem.
- Um aluno é impedido de enviar para listas restritas à secretaria.
- A demonstração corre integralmente sem Internet.

## 3. Domínios, perfis e permissões

Cada conta pertence a um perfil, e cada perfil tem um domínio de exibição próprio e permissões de envio definidas. A forma do domínio fica fixada em **`alunos`** (plural), em paralelo com os restantes perfis.

| Perfil | Domínio de exibição | Exemplo | Pode enviar para | Pode usar listas |
| --- | --- | --- | --- | --- |
| Aluno | `@alunos.ulan.ao` | `teste@alunos.ulan.ao` | Alunos, professores, secretaria | Só as listas de que é membro, para ler |
| Professor | `@professores.ulan.ao` | `prof.silva@professores.ulan.ao` | Todos os perfis | Listas das suas turmas |
| Secretaria | `@secretaria.ulan.ao` | `geral@secretaria.ulan.ao` | Todos os perfis | Todas as listas |
| Direcção | `@direccao.ulan.ao` | `director@direccao.ulan.ao` | Todos os perfis | Todas as listas |

A lista de perfis é **configurável**: acrescentar um novo perfil (por exemplo, `@biblioteca.ulan.ao`) é uma linha na tabela de perfis, sem alterar código.

**Listas de distribuição.** Um endereço como `turma-eng1@alunos.ulan.ao` entrega a mesma mensagem a todos os membros. Cada lista tem uma regra de quem pode escrever-lhe: só a secretaria e os professores da turma, ou qualquer utilizador autenticado. É uma funcionalidade típica de e-mail institucional e demonstra bem as permissões por perfil.

## 4. Arquitectura e tecnologias

A aplicação é o próprio sistema de correio: guarda e entrega as mensagens internamente. Serviços externos são um extra opcional, nunca uma dependência.

| Camada | Tecnologia | Função |
| --- | --- | --- |
| Interface | HTML/CSS com paleta e logótipo ULAN | Caixa de entrada, composição, pastas, pesquisa |
| Aplicação web | Sinatra (Ruby) | Rotas, sessões, regras de permissão |
| Base de dados | SQLite (via Sequel) | Contas, mensagens, estado por destinatário |
| Palavras-passe | `bcrypt` | Armazenamento seguro de credenciais |
| Segurança web | `rack-protection` (CSRF, XSS) | Protecção dos formulários e sessões |
| Envio externo (opcional) | gem `mail` + Mailpit local | Demonstrar SMTP real em ambiente de teste |

**Fluxo de entrega interna**

1. O utilizador compõe a mensagem e a aplicação valida o remetente e as permissões do perfil.
2. A aplicação resolve cada destinatário (conta individual ou lista) para contas concretas.
3. A mensagem é gravada uma vez e é criada uma entrada por destinatário, na pasta Caixa de entrada.
4. Uma cópia fica na pasta Enviados do remetente.
5. O destinatário vê a mensagem na sua caixa, marcada como não lida.

**Modo SMTP opcional.** Para mostrar o protocolo real, a aplicação pode enviar uma cópia para o **Mailpit** (servidor SMTP local de testes, com interface web e API), em `localhost:1025`. Não sai nada para a Internet. Funciona como demonstração complementar, não como base do sistema.

## 5. Funcionalidades

A interface é **web**, com identidade visual ULAN, acessível no computador anfitrião e na rede local. A opção CLI fica excluída, porque não permite mostrar essa identidade.

**5.1 Gestão de contas**

- Cadastro público de utilizadores como Aluno, com endereço no domínio `@alunos.ulan.ao`; o próprio utilizador escolhe o nome e a palavra-passe.
- Criação administrativa de contas de qualquer perfil, escolhendo nome, perfil e endereço no domínio correspondente. Os privilégios de Secretaria e Direcção não estão disponíveis no cadastro público.
- Login e logout com sessão segura; a conta activa e o respectivo endereço ficam sempre visíveis.
- Contas de demonstração pré-carregadas (um aluno, um professor, a secretaria) para a apresentação.

**5.2 Leitura**

- Lista de mensagens com remetente, assunto, data e pré-visualização.
- Visualização da mensagem completa.
- Marcação como lida ou não lida.

**5.3 Envio**

- Composição com destinatário (conta ou lista), assunto e corpo.
- Responder e reencaminhar.
- Validação de permissões antes da entrega, com mensagem de erro clara quando o perfil não pode escrever ao destino.

**5.4 Organização**

- Pastas: Caixa de entrada, Enviados e Lixeira.
- Eliminar move a mensagem para a Lixeira; eliminar a partir da Lixeira é definitivo, só para o próprio utilizador.
- Pesquisa por assunto ou remetente.

**5.5 Administração (secretaria)**

- Gestão de listas de distribuição e dos seus membros.
- Consulta de contas e activação ou desactivação de contas.

## 6. Modelo de dados

A mensagem é guardada **uma só vez**; o estado de cada destinatário (pasta, lida, eliminada) fica numa tabela própria. É assim que funcionam os sistemas reais, e permite que um utilizador elimine uma mensagem sem a apagar aos outros.

| Tabela | Campos principais | Notas |
| --- | --- | --- |
| perfis | id, nome, domínio, pode\_enviar\_para, pode\_usar\_listas | Configurável; um registo por perfil |
| contas | id, nome, endereço (único), perfil\_id, senha\_hash, activa | Endereço = utilizador + domínio do perfil |
| listas | id, endereço (único), nome, regra\_de\_envio | Ex.: `turma-eng1@alunos.ulan.ao` |
| membros\_lista | lista\_id, conta\_id | Quem recebe as mensagens da lista |
| mensagens | id, remetente\_id, assunto, corpo, data\_envio, resposta\_a | Gravada uma vez |
| entregas | mensagem\_id, conta\_id, pasta, lida, eliminada | Uma linha por destinatário, mais uma para o remetente (Enviados) |

## 7. Segurança

O sistema é académico, mas aplica o mínimo de boas práticas, que é pouco esforço e mostra maturidade técnica.

| Aspecto | Medida |
| --- | --- |
| Palavras-passe | Guardadas com hash `bcrypt`, nunca em texto simples |
| Sessões | Cookie de sessão assinado, com expiração; logout invalida a sessão |
| Formulários | Token CSRF em todos os pedidos que alteram dados |
| Conteúdo das mensagens | Escape de HTML na apresentação, para evitar XSS |
| Base de dados | Consultas parametrizadas (Sequel), sem SQL concatenado |
| Autorização | Cada pedido verifica se a mensagem pertence ao utilizador autenticado |

**Fora do âmbito:** OAuth, autenticação de dois factores e cifragem das mensagens em repouso ou em trânsito.

## 8. Restrições e limitações

**Domínio e recepção.** Os domínios `ulan.ao` usados no sistema não têm configuração DNS nem registo MX. Por isso:

- Mensagens trocadas **entre contas do sistema** funcionam sempre, porque a entrega é interna.
- **Não é possível receber** mensagens enviadas de fora (Gmail, Outlook) para endereços `@alunos.ulan.ao`.
- **Não é possível enviar** para fora com esses endereços como remetente real. Isso exigiria domínio, DNS, SPF/DKIM e um servidor autorizado.

**Infra-estrutura.** Não se compra domínio nem alojamento, e o PC não é transformado em servidor público (porta 25 bloqueada por muitos ISP, reputação de IP, complexidade).

**Serviços temporários (Mailinator, Guerrilla Mail).** Ficam fora do desenho base: as caixas são públicas, a API de envio e recepção é paga ou instável, e podem mudar ou bloquear sem aviso. Se usados, são só uma demonstração opcional e nunca podem condicionar a apresentação.

**Funcionalidades.** Sem anexos avançados, etiquetas personalizadas, filtros automáticos, conversas encadeadas ou sincronização em tempo real.

**Persistência.** Base de dados SQLite local, sem garantias de produção, cópias de segurança ou escalabilidade.

## 9. Âmbito

| Componente | Estado | Observação |
| --- | --- | --- |
| Aplicação Ruby (Sinatra + SQLite) | Incluído | Núcleo do trabalho |
| Interface web com identidade ULAN | Incluído | Acesso local e LAN |
| Cadastro público de alunos | Incluído | Perfil fixo de aluno; não cria administradores |
| Contas multi-perfil (alunos, professores, secretaria, direcção) | Incluído | Perfis configuráveis |
| Entrega interna entre contas | Incluído | Base do sistema, funciona offline |
| Listas de distribuição com permissões | Incluído | Regras por perfil |
| Pastas, lixeira e pesquisa | Incluído | Caixa de entrada, Enviados, Lixeira |
| Segurança básica (bcrypt, CSRF, XSS) | Incluído | Mínimo exigido |
| Envio SMTP para Mailpit local | Opcional | Demonstração complementar |
| Receber ou enviar e-mail real externo | Excluído | Exige domínio, DNS e MX |
| Domínio próprio e servidor público | Excluído | Custo e inviabilidade técnica |
| Funcionalidades avançadas do Gmail | Excluído | Anexos, filtros, etiquetas, conversas |

## 10. Plano de implementação

As fases seguem a ordem de prioridade: se o tempo faltar, corta-se do fim, e o que fica já é uma demonstração completa.

1. **Fundação:** projecto Sinatra, esquema SQLite, perfis e contas, login com `bcrypt`. Resultado: entrar com contas de perfis diferentes.
2. **Núcleo de correio:** compor, enviar e entregar internamente; caixa de entrada e leitura. Resultado: um aluno escreve a um professor e este lê.
3. **Organização:** Enviados, Lixeira, lida/não lida, responder e reencaminhar.
4. **Perfis e listas:** regras de permissão por perfil, listas de distribuição, painel da secretaria.
5. **Identidade visual e segurança:** estilo ULAN, CSRF, escape de HTML, mensagens de erro claras.
6. **Extras:** pesquisa e, se sobrar tempo, envio de cópia para Mailpit.
7. **Ensaio da defesa:** dados de demonstração pré-carregados, roteiro de apresentação e teste sem Internet.

## 11. Riscos e mitigação

| Risco | Impacto | Mitigação |
| --- | --- | --- |
| Serviço externo indisponível na apresentação | Alto | Não há dependência: a entrega é interna e local |
| Sem Internet na sala | Alto | Tudo corre em localhost; testar em modo avião |
| Falha do computador | Alto | Cópia do projecto e da base de dados num segundo suporte; vídeo de reserva da demonstração |
| Tempo insuficiente | Médio | Plano por prioridades; pesquisa e extras ficam por último |
| Pergunta "isto é um e-mail real?" | Médio | Resposta preparada na secção 12: é uma simulação funcional |
| Dados de demonstração em estado inconsistente | Baixo | Script que repõe a base de dados com contas e mensagens iniciais |

## 12. Guia para a defesa

Mostrar que se compreende a diferença entre o protótipo e o e-mail real vale mais do que parecer que se construiu o Gmail.

| Elemento do e-mail real | Função | No Correio ULAN |
| --- | --- | --- |
| Registo MX (DNS) | Indica qual o servidor que recebe o correio de um domínio | Não existe; a entrega é interna |
| SMTP | Protocolo de envio entre servidores e do cliente para o servidor | Simulado pela entrega interna; real só no modo Mailpit opcional |
| IMAP / POP3 | Protocolos para o cliente ler a caixa de correio | Substituídos pela interface web |
| SPF / DKIM / DMARC | Provam que o remetente é legítimo | Fora do âmbito |
| Servidor de correio público | Recebe mensagens da Internet | Fora do âmbito (porta 25, IP, custo) |

**Roteiro de demonstração (cerca de 5 minutos)**

1. Entrar como aluno e mostrar o endereço `@alunos.ulan.ao` activo.
2. Enviar uma mensagem a um professor.
3. Entrar como professor, ler a mensagem e responder.
4. Entrar como secretaria e enviar a uma lista de turma.
5. Mostrar que o aluno não pode escrever a uma lista restrita.
6. Eliminar para a Lixeira e pesquisar por assunto.

## 13. Conclusão

O Correio ULAN é uma aplicação Ruby de correio institucional multi-perfil, com entrega interna e listas de distribuição, acessível em localhost e na rede local. Demonstra o ciclo completo de gestão de e-mail (receber, ler, enviar, organizar, eliminar) e as diferenças de permissões entre alunos, professores e funcionários.

Ao eliminar a dependência de serviços temporários e ao tratar os domínios `ulan.ao` como identidades internas, o projecto fica fiável, gratuito e defensável numa apresentação académica.
