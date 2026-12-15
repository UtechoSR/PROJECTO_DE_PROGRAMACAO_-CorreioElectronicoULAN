# Correio Electrónico ULAN

Aplicação académica de correio institucional local, construída com Ruby, Sinatra e SQLite. As mensagens são entregues entre contas da aplicação e não dependem de Internet nem de um servidor de e-mail público.

## Instalação e execução

No Ubuntu 26.04, executa este único comando na pasta do projecto:

```sh
./scripts/setup.sh
```

O script usa os arquivos oficiais principais do Ubuntu numa configuração temporária, instala Ruby, Bundler e as bibliotecas do projecto, prepara a base de dados e inicia o servidor. Não altera as fontes APT do computador nem usa RubyGems.org. Se o UFW já estiver activo, autoriza a porta 9292 apenas para a sub-rede privada ligada ao computador; não activa nem desactiva a firewall. O Ubuntu pode pedir a palavra-passe de `sudo`. Mantém o terminal aberto enquanto usas a aplicação; `Ctrl+C` pára o servidor.

Nas próximas vezes, inicia-a com:

```sh
./scripts/run.sh
```

Abre no computador o endereço `http://127.0.0.1:9292`. O terminal também mostra o endereço LAN, por exemplo `http://192.168.1.20:9292`; partilha esse endereço com dispositivos ligados à mesma rede Wi-Fi ou LAN. O computador que serve a aplicação deve permanecer ligado e o terminal aberto.

Novos utilizadores podem seleccionar **Criar conta** no login. O registo público cria sempre uma conta de Aluno (`@alunos.ulan.ao`), pede uma palavra-passe com pelo menos 8 caracteres e inicia a sessão após o cadastro. A Secretaria e a Direcção continuam a gerir contas e listas no painel **Administração**.

### Demonstração temporária pela Internet

Para permitir que alguém fora da tua rede veja a aplicação, executa:

```sh
./scripts/start-internet-demo.sh
```

O script descarrega o `cloudflared` oficial se ainda não estiver instalado, inicia uma cópia privada da aplicação em `127.0.0.1:9293` e cria um túnel temporário HTTPS. Não é preciso abrir portas no router nem alterar a firewall. Copia do terminal o endereço `https://…trycloudflare.com` e o código de acesso aleatório; envia ambos ao colega e ao professor, de preferência por canais separados. Eles introduzem o código antes de verem o login e usarem as contas demonstrativas ou criarem uma conta.

Mantém o terminal e o computador ligados durante a demonstração. `Ctrl+C` encerra o túnel e o servidor privado. O endereço temporário muda quando iniciares outra sessão. Quem tiver simultaneamente o endereço e o código poderá entrar enquanto o túnel estiver activo; usa este modo apenas para demonstrações e não guardes dados sensíveis. A aplicação não envia correio para endereços externos.

A palavra-passe inicial das contas de demonstração é `ulan123`.

| Perfil     | Endereço                         |
| ---------- | -------------------------------- |
| Aluno      | `ana@alunos.ulan.ao`             |
| Professor  | `prof.silva@professores.ulan.ao` |
| Secretaria | `geral@secretaria.ulan.ao`       |
| Direcção   | `director@direccao.ulan.ao`      |

A lista demonstrativa `turma-eng1@alunos.ulan.ao` é restrita à Secretaria e aos Professores. A Secretaria e a Direcção podem abrir **Administração** para gerir contas e listas.

## Configuração

`DATABASE_PATH` escolhe o ficheiro SQLite. `DATABASE_URL` aceita uma URL Sequel completa. `SESSION_SECRET` define a chave de assinatura das sessões. `DEMO_PASSWORD` escolhe a palavra-passe atribuída por omissão a contas criadas no painel.

O relay SMTP é desligado por omissão. Utilizadores da aplicação trocam mensagens entre contas locais; o sistema não envia mensagens para Gmail ou outros serviços externos. O relay Mailpit é opcional e não é instalado pelo script.

## Funcionalidades

- Cadastro público de contas de Aluno; contas administrativas mantêm-se restritas à Secretaria/Direcção.
- Acesso web pela rede local, além do próprio computador.
- Login com bcrypt e sessões; perfis configuráveis e endereços derivados do domínio do perfil.
- Caixa de entrada, Enviados, Lixeira, pesquisa, leitura, marcação de estado, resposta e reencaminhamento.
- Entrega transaccional para contas e listas com verificação de permissões.
- Painel da Secretaria/Direcção para criar e activar contas, criar listas e escolher membros.
- Formulários com token CSRF, consultas Sequel parametrizadas e escape HTML nas vistas.

O domínio `ulan.ao` é uma identidade interna do protótipo. Não recebe nem envia correio para a Internet.
