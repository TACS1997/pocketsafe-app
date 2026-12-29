# PocketSafe tutorial

[Português](#português) · [Back to the main page](README.md)

- [First steps](#first-steps)
- [Connect your bank](#connect-your-bank)
- [Catch purchases from notifications](#catch-purchases-from-notifications)

You don't need the last two to use the app. **For most people, notifications are the easy way to start:** they take a couple of minutes. The bank connection takes longer to set up, and brings in every booked movement.

## First steps
1. Install the app ([how to install](README.md#install)) and open it.
2. Add your accounts and what each one has today. They're in **More → Accounts**.
3. On **Home**, tap **+** to add an expense or income.
4. For a monthly limit, open **More → Budgets** and add one.
5. Turn on backups in **Settings → Backups & Import/Export → Daily backup on this phone**. On the first time you open the app each day, it saves a copy to `Documents/PocketSafe`. The last 14 are kept. Copy one to another place now and then, because they're lost with the phone. The files aren't encrypted, so keep them private. To bring one back, use **Import PocketSafe Data File** on the same page.

## Connect your bank

PocketSafe can fetch your movements straight from your bank. It can only read: it can't pay or move money. Nothing enters your accounts in the app until you tap **Add**.

The connection goes through [Enable Banking](https://enablebanking.com/), a Finnish company supervised by Finland's financial authority. It's free for personal use, but each person has to register and can only connect their own accounts. It isn't for businesses.

You need:
- your email address
- your bank login
- some patience the first time

In the app, open **More → Bank connection → Step by step guide**. It has the same steps as this page, with buttons to open each site and copy each text. If you can, do it all in the phone's browser.

<p><img src="docs/tutorial/guide-en.png" width="300" alt="The step by step guide in PocketSafe"></p>

### 1. Register at Enable Banking
Open [the sign-in page](https://enablebanking.com/sign-in/), write your email and open the link they send you. There's no password.

### 2. Create an application
"Application" is only the name Enable Banking gives to your registration. You don't have to program anything.

1. Open [API applications](https://enablebanking.com/cp/applications).
2. Under "Add a new application", choose **Production**.
3. Choose **Generate in the browser (using SubtleCrypto) and export private key**.

### 3. Fill in the form
Copy each text exactly:

| Field | What to write |
| --- | --- |
| Application name | `PocketSafe` |
| Allowed redirect URLs | `https://tacs1997.github.io/pocketsafe-app/bank` |
| Application description | `Personal budgeting app. Reads my own bank accounts, for my own use only.` |
| Email for data protection matters | your own email |
| Privacy URL | `https://github.com/TACS1997/pocketsafe-app/blob/main/PRIVACY.md` |
| Terms URL | `https://github.com/TACS1997/pocketsafe-app/blob/main/README.md` |

The redirect URL is the page that takes you back to PocketSafe after the bank login. If it's wrong by one letter, the connection fails.

### 4. Register and keep the file
Tap **Register**. A file ending in `.pem` is downloaded. It's your private key.

> **Never send this file to anyone**, not even to ask for help. Don't rename it: its name is the ID of your application. If you did this on a computer, copy it to the phone with a cable, not by email or chat.

### 5. Link your accounts at Enable Banking
Tap **Activate by linking accounts**, choose your country and bank, and log in. When it's done, the application shows **Active**.

Only the accounts you link here can be read. To use a second bank, come back and tap **Link accounts**.

### 6. Give the file to PocketSafe
1. In the app's guide, tap **Choose the .pem file**. It's usually in Downloads.
2. Tap **Test the setup**.
3. When the test passes, delete the file from Downloads or keep it somewhere safe.

The key is stored encrypted on the phone and never goes into backups. Enable Banking itself advises against keeping these keys in phone apps: someone who took control of your phone could read the accounts you linked, though not move money. Keep a screen lock on the phone.

### 7. Connect the bank
1. Tap **Choose your bank** and log in once more. This happens in the browser, on your bank's site. PocketSafe never sees your password.
2. Tap **Back to PocketSafe** at the end.
3. For each bank account, say which PocketSafe account it is.

### Using it day to day
New movements appear in **To look at**:

- **Add** puts the movement in the app.
- **Compare** appears when it may already be there, so you don't add it twice.
- **Ignore** leaves it out.

The app checks when you open it, at most every 6 hours, because many banks only allow about 4 checks a day. **Check now** checks straight away. Card payments appear once the bank books them, which can take a day or two.

Banks usually ask you to log in again every 180 days. The app warns you a week before.

To stop, use **Disconnect** for a bank or **Remove the key** for everything. You can also delete the application at Enable Banking.

### If something goes wrong

| What happened | What to do |
| --- | --- |
| The browser didn't return to the app | Copy the whole address from the browser and tap **Didn't come back to the app?** |
| The login worked but no account shows | Link that account at Enable Banking first (step 5) |
| It says the return address is missing | In API applications: ⋮ → Edit, add the redirect URL from step 3 and save |
| The key is refused | Check that the application still exists and that the phone's date and time are right |
| You renamed the file | Paste the Application ID from the Enable Banking page |
| Too many checks | Wait about 6 hours |
| Your bank isn't in the list | Use notifications (below) or **More → Check bank statement** |
| The permission ended | Choose your bank and log in again |

## Catch purchases from notifications

When you pay, your bank app or Google Wallet shows a notification. PocketSafe reads it on the phone and asks if you want to add the purchase. Nothing is added until you say so, and the notifications never leave the phone.

<p><img src="docs/tutorial/question-en.png" width="420" alt="Notification: €23.45 at Corner Shop. Add it to PocketSafe? Add, Ignore"></p>

Only amounts in euros are recognised.

### 1. Turn it on
Open **Settings → Automatic → Purchase catching**. **What it needs** shows what's missing, with a **Fix** button next to it.

<p><img src="docs/tutorial/needs-en.png" width="300" alt="The Purchase catching page, with a list of what is missing"></p>

- **Read the notifications:** tap **Fix**, find PocketSafe in Android's list and turn it on.
- **Show the question "Add it?":** let PocketSafe show notifications.
- **An app from your bank:** see step 2.
- On Xiaomi phones there are two more: **Starts by itself** and **Battery with no limits**. Without them, the phone closes PocketSafe and purchases are missed.

**Is the switch greyed out?** Android 13 and newer does this to apps installed from a file. Tap **Open App info**, then ⋮ at the top right, then **Allow restricted settings**. Go back and try again.

### 2. Choose the apps to read
Google Wallet, MB WAY, Revolut, Trade Republic, Caixadirecta and novobanco are read from the start, if you have them.

Any other bank app appears in **Apps read** after its first notification with an amount in euros. Turn it on there. Mail apps are only read for emails about direct debits and bank statements.

### 3. Turn on notifications in the bank app
PocketSafe can only read what your bank app shows. The **?** next to each app explains where to turn it on. Menu names may change with updates.

| App | Where |
| --- | --- |
| Google Wallet | Your picture → Wallet settings → Manage Wallet notifications → Purchases |
| MB WAY | More → Settings → Notifications |
| Revolut | Always on. Check that Android isn't blocking them |
| Trade Republic | Settings → Notifications |
| Caixadirecta | Menu → Definições → Notificações → Sim |
| novobanco | Definições → Notificações → Criar notificação, one for each kind. For money coming in, use "Quando tiver um Crédito em Conta acima de" with 0 |
| moey! | Profile → Settings → Notifications |
| Others | Look for Notifications or Alerts in the settings, and set the minimum amount to 0 |

### 4. Test it
Make a small payment. The question should appear within seconds. Tap **Add**, check the category and account, and save.

If you miss the notification, the purchase stays in **Waiting for you** on the same page:

<p><img src="docs/tutorial/waiting-en.png" width="420" alt="The Purchase catching page with one payment waiting"></p>

### If something goes wrong

| What happened | What to do |
| --- | --- |
| No question appears | See whether **Last notification read** changed. If it didn't, go back to **What it needs** |
| It worked and then stopped | The phone is closing the app. In App info, set the battery to no restrictions |
| The bank app isn't in the list | It appears after its first notification with an amount in euros. Check step 3 |
| Nothing was asked for one payment | Look in **Already in the app**. If it's a different purchase, tap it to add it |
| A payment is in **not understood** | Tap **Report to the developer** below the list. It opens GitHub, where everyone can read reports, so leave out personal data. The app doesn't include the notification's text |

You can use notifications and the bank connection together. The app looks for payments it already has before asking again.

Something not working? [Report it here](https://github.com/TACS1997/pocketsafe-app/issues).

---

# Português

[Voltar à página principal](README.md#português)

- [Primeiros passos](#primeiros-passos)
- [Ligar o banco](#ligar-o-banco)
- [Apanhar compras pelas notificações](#apanhar-compras-pelas-notificações)

Podes usar a app sem as duas últimas partes. **Para a maioria das pessoas, o mais fácil é começar pelas notificações**, que ficam prontas em poucos minutos. A ligação ao banco demora mais a preparar e traz todos os movimentos já lançados.

## Primeiros passos
1. Instala a app ([como instalar](README.md#português)) e abre-a.
2. Adiciona as tuas contas e o que cada uma tem hoje. Estão em **Mais → Contas**.
3. No **Início**, toca em **+** para adicionar uma despesa ou um rendimento.
4. Para teres um limite por mês, abre **Mais → Orçamentos** e adiciona um.
5. Liga as cópias em **Definições → Cópias de segurança e Importar/Exportar → Cópia diária neste telemóvel**. Na primeira vez que abres a app em cada dia, ela guarda uma cópia em `Documents/PocketSafe`. Ficam as últimas 14. Copia uma para outro sítio de vez em quando, porque se perdem com o telemóvel. Os ficheiros não são cifrados, por isso não os partilhes. Para recuperar uma, usa **Importar ficheiro de dados** na mesma página.

## Ligar o banco

O PocketSafe pode ir buscar os movimentos diretamente ao teu banco. Só consegue ler: não pode pagar nem mexer no dinheiro. Nada entra nas tuas contas da app sem tocares em **Adicionar**.

A ligação passa pelo [Enable Banking](https://enablebanking.com/), uma empresa finlandesa supervisionada pela autoridade financeira da Finlândia. É grátis para uso pessoal, mas cada pessoa tem de se registar e só pode ligar as suas próprias contas. Não serve para empresas.

Precisas de:
- o teu email
- os dados de acesso ao teu banco
- alguma paciência na primeira vez

Na app, abre **Mais → Ligação ao banco → Guia passo a passo**. Tem os mesmos passos desta página, com botões para abrir cada site e copiar cada texto. Se puderes, faz tudo no navegador do telemóvel.

<p><img src="docs/tutorial/guide-pt.png" width="300" alt="O guia passo a passo no PocketSafe"></p>

### 1. Regista-te no Enable Banking
Abre [a página de entrada](https://enablebanking.com/sign-in/), escreve o teu email e abre a ligação que te enviam. Não há palavra-passe.

### 2. Cria uma aplicação
"Aplicação" é só o nome que o Enable Banking dá ao teu registo. Não precisas de programar nada. O site está em inglês.

1. Abre [API applications](https://enablebanking.com/cp/applications).
2. Em "Add a new application", escolhe **Production**.
3. Escolhe **Generate in the browser (using SubtleCrypto) and export private key**.

### 3. Preenche o formulário
Copia cada texto tal como está:

| Campo | O que escrever |
| --- | --- |
| Application name | `PocketSafe` |
| Allowed redirect URLs | `https://tacs1997.github.io/pocketsafe-app/bank` |
| Application description | `Personal budgeting app. Reads my own bank accounts, for my own use only.` |
| Email for data protection matters | o teu email |
| Privacy URL | `https://github.com/TACS1997/pocketsafe-app/blob/main/PRIVACY.md` |
| Terms URL | `https://github.com/TACS1997/pocketsafe-app/blob/main/README.md` |

O "redirect URL" é a página que te traz de volta ao PocketSafe depois de entrares no banco. Se tiver uma letra errada, a ligação falha.

### 4. Regista e guarda o ficheiro
Toca em **Register**. É transferido um ficheiro que acaba em `.pem`. É a tua chave privada.

> **Nunca envies este ficheiro a ninguém**, nem para pedir ajuda. Não lhe mudes o nome, porque o nome é o ID da tua aplicação. Se fizeste isto num computador, passa-o para o telemóvel por cabo e não por email nem por mensagem.

### 5. Liga as tuas contas no Enable Banking
Toca em **Activate by linking accounts**, escolhe o país e o banco e entra. No fim, a aplicação mostra **Active**.

Só podem ser lidas as contas que ligares aqui. Para usares um segundo banco, volta a esta página e toca em **Link accounts**.

### 6. Dá o ficheiro ao PocketSafe
1. No guia da app, toca em **Escolher o ficheiro .pem**. Costuma estar nas Transferências.
2. Toca em **Testar a configuração**.
3. Quando o teste passar, apaga o ficheiro das Transferências ou guarda-o num sítio seguro.

A chave fica cifrada no telemóvel e nunca vai nas cópias de segurança. O próprio Enable Banking desaconselha guardar estas chaves em apps de telemóvel: quem tomasse conta do teu telemóvel podia ler as contas que ligaste, mas não mexer no dinheiro. Mantém o telemóvel com bloqueio de ecrã.

### 7. Liga o banco
1. Toca em **Escolher o banco** e entra outra vez. Isto acontece no navegador, no site do teu banco. O PocketSafe nunca vê a tua palavra-passe.
2. No fim, toca em **Voltar ao PocketSafe**.
3. Para cada conta do banco, diz qual é a conta no PocketSafe.

### No dia a dia
Os movimentos novos aparecem em **Por rever**:

- **Adicionar** põe o movimento na app.
- **Comparar** aparece quando ele já pode lá estar, para não o adicionares duas vezes.
- **Ignorar** deixa-o de fora.

A app verifica quando a abres, no máximo de 6 em 6 horas, porque muitos bancos só deixam cerca de 4 consultas por dia. **Verificar agora** verifica logo. Os pagamentos com cartão aparecem quando o banco os lança, o que pode demorar um ou dois dias.

Os bancos costumam pedir para entrares de novo a cada 180 dias. A app avisa uma semana antes.

Para parar, usa **Desligar** num banco ou **Remover a chave** para tudo. Também podes apagar a aplicação no Enable Banking.

### Se alguma coisa correr mal

| O que aconteceu | O que fazer |
| --- | --- |
| O navegador não voltou à app | Copia o endereço completo do navegador e toca em **Não voltou à app?** |
| A entrada resultou mas não aparece nenhuma conta | Liga primeiro essa conta no Enable Banking (passo 5) |
| Diz que falta o endereço de retorno | Em API applications: ⋮ → Edit, acrescenta o redirect URL do passo 3 e guarda |
| A chave é recusada | Vê se a aplicação ainda existe e se a data e a hora do telemóvel estão certas |
| Mudaste o nome ao ficheiro | Cola o Application ID que está na página do Enable Banking |
| Demasiadas consultas | Espera cerca de 6 horas |
| O teu banco não está na lista | Usa as notificações (em baixo) ou **Mais → Verificar extrato bancário** |
| A autorização acabou | Escolhe o banco e entra outra vez |

## Apanhar compras pelas notificações

Quando pagas, a app do banco ou o Google Wallet mostra uma notificação. O PocketSafe lê-a no telemóvel e pergunta se queres adicionar a compra. Nada é adicionado sem dizeres que sim e as notificações nunca saem do telemóvel.

<p><img src="docs/tutorial/question-pt.png" width="420" alt="Notificação: 23,45 € em Corner Shop. Adicionar ao PocketSafe? Adicionar, Ignorar"></p>

Só são reconhecidos valores em euros.

### 1. Liga
Abre **Definições → Automático → Apanhar compras**. **O que é preciso** mostra o que falta, com um botão **Resolver** ao lado.

<p><img src="docs/tutorial/needs-pt.png" width="300" alt="A página Apanhar compras, com a lista do que falta"></p>

- **Ler as notificações:** toca em **Resolver**, procura o PocketSafe na lista do Android e liga-o.
- **Mostrar a pergunta "Adicionar?":** deixa o PocketSafe mostrar notificações.
- **Uma app do teu banco:** vê o passo 2.
- Nos telemóveis Xiaomi há mais duas: **Início automático** e **Bateria sem restrições**. Sem elas, o telemóvel fecha o PocketSafe e perdem-se compras.

**O interruptor está cinzento?** O Android 13 e mais recentes fazem isto às apps instaladas por ficheiro. Toca em **Abrir Informações da app**, depois em ⋮ em cima à direita e em **Permitir definições restritas**. Volta atrás e tenta outra vez.

### 2. Escolhe as apps a ler
O Google Wallet, MB WAY, Revolut, Trade Republic, Caixadirecta e novobanco são lidos desde o início, se os tiveres.

Qualquer outra app de banco aparece em **Apps lidas** depois da primeira notificação com um valor em euros. Liga-a aí. Nas apps de email só são lidos os avisos de débito direto e os extratos do banco.

### 3. Liga as notificações na app do banco
O PocketSafe só consegue ler o que a app do banco mostra. O **?** ao lado de cada app explica onde se liga. Os nomes dos menus podem mudar com as atualizações.

| App | Onde |
| --- | --- |
| Google Wallet | A tua fotografia → Definições da Wallet → Gerir notificações da Wallet → Compras |
| MB WAY | Mais → Definições → Notificações |
| Revolut | Sempre ligadas. Confirma que o Android não as bloqueia |
| Trade Republic | Definições → Notificações |
| Caixadirecta | Menu → Definições → Notificações → Sim |
| novobanco | Definições → Notificações → Criar notificação, uma para cada tipo. Para o dinheiro que entra, usa "Quando tiver um Crédito em Conta acima de" com 0 |
| moey! | Perfil → Definições → Notificações |
| Outras | Procura Notificações ou Alertas nas definições e põe o valor mínimo a 0 |

### 4. Experimenta
Faz um pagamento pequeno. A pergunta deve aparecer em segundos. Toca em **Adicionar**, confirma a categoria e a conta e guarda.

Se perderes a notificação, a compra fica em **À sua espera** na mesma página:

<p><img src="docs/tutorial/waiting-pt.png" width="420" alt="A página Apanhar compras com um pagamento à espera"></p>

### Se alguma coisa correr mal

| O que aconteceu | O que fazer |
| --- | --- |
| Não aparece nenhuma pergunta | Vê se a **Última notificação lida** mudou. Se não mudou, volta a **O que é preciso** |
| Funcionou e depois parou | O telemóvel está a fechar a app. Nas Informações da app, põe a bateria sem restrições |
| A app do banco não está na lista | Aparece depois da primeira notificação com um valor em euros. Vê o passo 3 |
| Um pagamento não deu pergunta | Procura-o em **Já estavam na app**. Se for outra compra, toca nela para a adicionar |
| Um pagamento está nas **não percebidas** | Toca em **Enviar ao programador**, por baixo da lista. Abre o GitHub, onde toda a gente pode ler, por isso não escrevas dados pessoais. A app não inclui o texto da notificação |

Podes usar as notificações e a ligação ao banco ao mesmo tempo. A app procura os pagamentos que já tem antes de voltar a perguntar.

Alguma coisa não funciona? [Comunica aqui](https://github.com/TACS1997/pocketsafe-app/issues).
