# fr-CA review — functional completion strings (SUPERSEDED, kept for the record)

> **Superseded 2026-11-26.** Batches 1–5 (109 pairs) were FINALLY APPROVED by the product owner in
> `Twinnin-frCA-M11H-FINAL-APPROVED-109.xlsx` and are imported and in the ledger. Batches 6–7 (42 pairs) are under
> review separately in `Twinnin-frCA-m11h-new-42.md`. The French columns below are the pre-approval drafts.


**Status: Claude DRAFT French. Nothing here is approved, and nothing goes into `ledger.json` until you approve it.**
Batches 1–5 are the 109 pairs from 2026-11-25: the 94 app strings in `Twinnin-frCA-m11h-approval.xlsx` and the admin
console's 15 data-rights strings. Batches 6–7 (42 pairs) were added on 2026-11-26.

**How to review:** reply per batch, for example:
* "Batch 1 approved";
* "Batch 1 approved except 12: <your French>";
* "Batch 1 approved with Claude's suggestions on 3, 4, 7".

A **Suggestion** is a change Claude recommends on a second read. It is **not** applied: the French column is what the
app shows today. `{name}`, `{level}` and `{game}` are placeholders and must stay exactly as written.

**Decided 2026-11-26:** the level names (rows 34–37) stay in English, like the game titles.

## Batch 1 — In the game: escalation and Game Now (27)

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 1 | `escalationQuestion` | Take it up to {level}? | Passer à {level}? | Use « au niveau » as row 2 does: « Passer au niveau {level}? » |
| 2 | `escalationExplainer` | Only if you both say yes. Otherwise you'll keep playing at {level}, and nobody is told who chose what. | Seulement si vous dites oui tous les deux. Sinon, vous continuerez à jouer au niveau {level}, et personne ne saura qui a choisi quoi. |  |
| 3 | `escalationYes` | Yes, go to {level} | Oui, passer à {level} | Same: « Oui, passer au niveau {level} ». |
| 4 | `escalationStay` | Stay at {level} | Rester à {level} | Same: « Rester au niveau {level} ». |
| 5 | `gameNowRow` | Play now | Jouer maintenant |  |
| 6 | `gameNowRowDetail` | Get paired with someone free to play right now | Être jumelé avec une personne libre pour jouer maintenant | « Être jumelé » is masculine. Neutral: « Jumelage avec une personne libre de jouer maintenant ». |
| 7 | `gameNowTitle` | Play now | Jouer maintenant |  |
| 8 | `gameNowIntro` | Pick a game. We'll pair you with someone who's free right now and fits your preferences. You'll both choose whether to play. | Choisissez un jeu. Nous vous jumellerons avec une personne libre en ce moment qui correspond à vos préférences. Vous choisirez tous les deux de jouer ou non. |  |
| 9 | `gameNowChoose` | Find someone to play with | Trouver quelqu'un avec qui jouer |  |
| 10 | `gameNowSearching` | Looking for someone to play {game} | Recherche d'une personne pour jouer à {game} |  |
| 11 | `gameNowSearchingBody` | This can take a few minutes, and sometimes no one is free. You can stop any time. | Cela peut prendre quelques minutes, et parfois personne n'est libre. Vous pouvez arrêter en tout temps. |  |
| 12 | `gameNowStop` | Stop looking | Arrêter la recherche |  |
| 13 | `gameNowFound` | Play {game} with {name}? | Jouer à {game} avec {name}? |  |
| 14 | `gameNowFoundBody` | You both decide. If either of you says not this time, nobody is told who. | Vous décidez tous les deux. Si l'un de vous dit pas cette fois, personne ne saura qui. | Quote the button: « Si l’un de vous répond « Pas cette fois », personne ne saura qui. » |
| 15 | `gameNowPlay` | Play | Jouer |  |
| 16 | `gameNowNotThisTime` | Not this time | Pas cette fois |  |
| 17 | `gameNowDecided` | Thanks, we'll take it from here | Merci, on s'occupe du reste | « on » is more casual than the rest of the app. Option: « Merci, nous nous occupons du reste ». |
| 18 | `gameNowDecidedBody` | If the game is on, it starts in a moment. If not, you can try again. | Si la partie a lieu, elle commence dans un instant. Sinon, vous pourrez réessayer. |  |
| 19 | `gameNowStarted` | Your game is starting | Votre partie commence |  |
| 20 | `gameNowClosed` | This game didn't start | Cette partie n'a pas commencé |  |
| 21 | `gameNowClosedBody` | That happens. Nobody is told why, and nothing about it counts against you. | Ça arrive. Personne ne sait pourquoi, et cela ne compte pas contre vous. | « compte contre vous » is an anglicism. Option: « …et cela ne vous pénalise d’aucune façon. » |
| 22 | `gameNowTryAgain` | Try again | Réessayer |  |
| 23 | `gameNowUnavailable` | No one's free to play right now | Personne n'est libre pour jouer en ce moment |  |
| 24 | `gameNowUnavailableBody` | Turn-based games don't need you both online at once. Invite one of your matches and play at your own pace. | Les jeux au tour par tour n'exigent pas que vous soyez en ligne en même temps. Invitez un de vos matchs et jouez à votre rythme. |  |
| 25 | `gameNowInviteMatch` | Invite a match | Inviter un match |  |
| 26 | `gameNowInviteMatchDetail` | Play turn by turn, whenever suits you both | Jouer tour par tour, quand ça vous convient à tous les deux |  |
| 27 | `gameNowCheckFailed` | We couldn't check just now. We'll keep trying. | Vérification impossible pour le moment. Nous continuons d'essayer. |  |

## Batch 2 — Comfort level, language, region (19)

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 28 | `accountLoadFailed` | This couldn't be loaded. Check your connection and try again. | Impossible de charger cette page. Vérifiez votre connexion et réessayez. |  |
| 29 | `languageTitle` | Language | Langue |  |
| 30 | `languageIntro` | Twinnin, your game prompts and your notifications use this language. | Twinnin, les questions de vos jeux et vos notifications utilisent cette langue. |  |
| 31 | `languageFailed` | Your language couldn't be changed. Try again. | Impossible de changer la langue. Réessayez. |  |
| 32 | `comfortTitle` | Comfort level | Niveau de confort |  |
| 33 | `comfortIntro` | The most intense level you're open to. Every new game still starts at Icebreaker, and nothing goes further unless you both agree. | Le niveau le plus intense qui vous convient. Chaque nouveau jeu commence quand même à Icebreaker, et rien ne va plus loin sans votre accord à tous les deux. | « commence quand même à Icebreaker » → « commence quand même au niveau Icebreaker ». |
| 34 | `comfortIcebreaker` | Icebreaker | Icebreaker |  |
| 35 | `comfortRomantic` | Romantic | Romantic |  |
| 36 | `comfortFlirty` | Flirty | Flirty |  |
| 37 | `comfortChemistry` | Chemistry | Chemistry |  |
| 38 | `comfortIcebreakerDetail` | Light, easy questions only | Seulement des questions légères et faciles |  |
| 39 | `comfortRomanticDetail` | Up to questions about romance and what you're looking for | Jusqu'aux questions sur la romance et ce que vous recherchez |  |
| 40 | `comfortFlirtyDetail` | Up to playful, flirtatious questions | Jusqu'aux questions taquines et séductrices |  |
| 41 | `comfortChemistryDetail` | Up to more personal questions about attraction | Jusqu'aux questions plus personnelles sur l'attirance |  |
| 42 | `comfortFailed` | Your comfort level couldn't be changed. Try again. | Impossible de changer votre niveau de confort. Réessayez. |  |
| 43 | `regionTitle` | Your region | Votre région |  |
| 44 | `regionBody` | Your region decides which rules, age requirements and safety resources apply to your account. | Votre région détermine les règles, les exigences d'âge et les ressources de sécurité qui s'appliquent à votre compte. |  |
| 45 | `regionChangeRow` | Moved somewhere new? | Vous avez déménagé? |  |
| 46 | `regionChangeDetail` | Ask Help & support to update your region | Demandez à l'aide et au soutien de mettre à jour votre région | Name the screen as approved elsewhere: « Demandez à Aide et soutien de mettre à jour votre région ». |

## Batch 3 — You tab rows and sign out (27)

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 47 | `signOutHeadline` | Sign out? | Se déconnecter? |  |
| 48 | `signOutBody` | You can sign back in any time. | Vous pouvez vous reconnecter en tout temps. |  |
| 49 | `signOutAction` | Sign out | Se déconnecter |  |
| 50 | `youProfileSection` | Your profile | Votre profil |  |
| 51 | `youEditProfileRow` | Edit profile | Modifier le profil |  |
| 52 | `youEditProfileDetail` | Name, gender and bio | Nom, genre et bio |  |
| 53 | `youInterestsRow` | Interests | Intérêts |  |
| 54 | `youInterestsDetail` | What you're into | Ce qui vous passionne |  |
| 55 | `youPhotosRow` | Photos | Photos |  |
| 56 | `youPhotosDetail` | Add or remove photos | Ajouter ou retirer des photos |  |
| 57 | `youPreferencesRow` | Dating preferences | Préférences de rencontre |  |
| 58 | `youPreferencesDetail` | Who you'd like to meet | Qui vous aimeriez rencontrer |  |
| 59 | `youComfortRow` | Comfort level | Niveau de confort |  |
| 60 | `youComfortDetail` | How far games can go | Jusqu'où les jeux peuvent aller |  |
| 61 | `youSettingsSection` | Settings | Paramètres |  |
| 62 | `youLanguageRow` | Language | Langue |  |
| 63 | `youRegionRow` | Region | Région |  |
| 64 | `youRegionDetail` | Where your account is set | Où votre compte est établi |  |
| 65 | `youSafetySection` | Safety and privacy | Sécurité et confidentialité |  |
| 66 | `youBlockedRow` | Blocked accounts | Comptes bloqués |  |
| 67 | `youBlockedDetail` | People you've blocked | Les personnes que vous avez bloquées |  |
| 68 | `youSafetyResourcesRow` | Safety resources | Ressources de sécurité |  |
| 69 | `youSafetyResourcesDetail` | Support lines where you are | Lignes de soutien près de chez vous |  |
| 70 | `youPrivacyRow` | Privacy and your data | Confidentialité et vos données |  |
| 71 | `youPrivacyDetail` | Request a copy or deletion | Demander une copie ou la suppression |  |
| 72 | `youSignOutRow` | Sign out | Se déconnecter |  |
| 73 | `youSignOutDetail` | End this session on this device | Mettre fin à la session sur cet appareil |  |

## Batch 4 — Blocked accounts, unblock, unmatch, privacy requests (21)

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 74 | `blockedTitle` | Blocked accounts | Comptes bloqués |  |
| 75 | `blockedIntro` | People you've blocked can't see you, message you, call you or play with you. | Les personnes que vous avez bloquées ne peuvent pas vous voir, vous écrire, vous appeler ni jouer avec vous. |  |
| 76 | `blockedEmpty` | You haven't blocked anyone. | Vous n'avez bloqué personne. |  |
| 77 | `blockedUnknownName` | Someone | Une personne |  |
| 78 | `blockedUnblockAction` | Unblock | Débloquer |  |
| 79 | `unblockConfirmHeadline` | Unblock {name}? | Débloquer {name}? |  |
| 80 | `unblockConfirmBody` | They won't be told. Your match and any conversation you had stay ended. | Cette personne n'en sera pas informée. Votre match et vos conversations restent terminés. |  |
| 81 | `unblockConfirmAction` | Unblock | Débloquer |  |
| 82 | `privacyTitle` | Privacy and your data | Confidentialité et vos données |  |
| 83 | `privacyIntro` | You can ask for a copy of your data or ask us to delete your account. Your request goes to our team through Help & support, and we'll reply there. | Vous pouvez demander une copie de vos données ou la suppression de votre compte. Votre demande est transmise à notre équipe par l'aide et le soutien, et nous vous répondrons à cet endroit. | Same: « …est transmise à notre équipe par Aide et soutien… ». |
| 84 | `privacyExportRow` | Request a copy of your data | Demander une copie de vos données |  |
| 85 | `privacyExportDetail` | We'll confirm it's you before sending anything | Nous confirmerons votre identité avant d'envoyer quoi que ce soit |  |
| 86 | `privacyDeleteRow` | Request account deletion | Demander la suppression du compte |  |
| 87 | `privacyDeleteDetail` | Once it's carried out, it can't be undone | Une fois effectuée, elle ne peut pas être annulée | « elle » is ambiguous. Option: « Une fois effectuée, la suppression est irréversible ». |
| 88 | `privacyExportDraft` | I'd like a copy of my data. | J'aimerais recevoir une copie de mes données. |  |
| 89 | `privacyDeleteDraft` | I'd like my account deleted. | J'aimerais que mon compte soit supprimé. |  |
| 90 | `unmatchRow` | Unmatch {name} | Annuler le match avec {name} |  |
| 91 | `unmatchRowDetail` | End this connection for both of you | Mettre fin à cette connexion pour vous deux |  |
| 92 | `unmatchConfirmHeadline` | Unmatch {name}? | Annuler le match avec {name}? |  |
| 93 | `unmatchConfirmBody` | Your chat, date plans and calls with {name} end for both of you. This can't be undone, and {name} won't be told why. | Votre clavardage, vos projets de rendez-vous et vos appels avec {name} prennent fin pour vous deux. C'est irréversible, et {name} ne saura pas pourquoi. | « clavardage » appears nowhere else; approved copy says « conversation ». Option: « Votre conversation, vos projets… » |
| 94 | `unmatchConfirmAction` | Unmatch | Annuler le match |  |

## Batch 5 — Admin console: data-rights panel (15)

Operator-facing only (`admin/i18n.js`); never shown to members.

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 95 | `rightsTitle` | Data-rights request | Demande relative aux droits sur les données | |
| 96 | `rightsHint` | Each step is refused by the server while its switch is off or your role does not hold it. Verify identity on THIS case before any request. | Chaque étape est refusée par le serveur tant que son interrupteur est désactivé ou que votre rôle ne la détient pas. Vérifiez l'identité dans CETTE demande avant toute requête. | |
| 97 | `rightsMethod` | How identity was verified | Méthode de vérification de l'identité | |
| 98 | `rightsEvidence` | Evidence reference (no personal data) | Référence de preuve (aucune donnée personnelle) | |
| 99 | `rightsVerify` | Record identity verification | Consigner la vérification d'identité | |
| 100 | `rightsVerification` | Verification id | Identifiant de vérification | |
| 101 | `rightsExport` | Request data export | Demander l'exportation des données | |
| 102 | `rightsDelete` | Request account deletion | Demander la suppression du compte | |
| 103 | `rightsRequest` | Export request id | Identifiant de la demande d'exportation | |
| 104 | `rightsLink` | Issue export link | Émettre le lien d'exportation | |
| 105 | `rightsVerified` | Identity verification recorded. | Vérification d'identité consignée. | |
| 106 | `rightsRequested` | Request recorded. | Demande consignée. | |
| 107 | `rightsDeleteConfirm` | Request deletion of this person's account? Execution stays governed by the deletion switch and legal holds. | Demander la suppression du compte de cette personne? L'exécution reste soumise à l'interrupteur de suppression et aux retenues légales. | |
| 108 | `rightsLinkIssued` | Link (shown once, share only through the case): | Lien (affiché une seule fois, à transmettre uniquement par la demande) : | |
| 109 | `rightsLinkNone` | No link was issued. | Aucun lien n'a été émis. | |

## Batch 6 — Reactions, in-call games and the Game Now push (19)

Added 2026-11-26. The push is a database template, not an app string.

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 110 | `reactionSurprised` | That surprised me | Ça me surprend | « Ça m’a surpris » would need gender agreement; « Ça me surprend » avoids it. |
| 111 | `reactionSeeYourPoint` | I see your point | Je vois ce que tu veux dire | Register: player to player, so « tu », while the app speaks to the user as « vous ». Alternative: « Je comprends ton point ». |
| 112 | `reactionKeepGoing` | Let's keep going | On continue |  |
| 113 | `reactionWasFun` | That was fun | C'était amusant |  |
| 114 | `reactionsCaption` | React | Réagir | Now the reaction row’s accessible name, not a visible line. |
| 115 | `reactionTheirs` | {name}: {reaction} | {name} : {reaction} |  |
| 116 | `reactionFailed` | Your reaction didn't send. Try again. | Votre réaction n'a pas été envoyée. Réessayez. |  |
| 117 | `callGamePlay` | Play a game | Jouer à un jeu |  |
| 118 | `callGameChoose` | Choose a game to play together | Choisissez un jeu à faire ensemble |  |
| 119 | `callGameInvited` | {name} wants to play {game} | {name} aimerait jouer à {game} |  |
| 120 | `callGameAccept` | Play | Jouer |  |
| 121 | `callGameDecline` | Not now | Pas maintenant |  |
| 122 | `callGameSent` | Invitation sent: {game} | Invitation envoyée : {game} |  |
| 123 | `callGameContinue` | Continue {game} | Reprendre {game} |  |
| 124 | `callGameBackToCall` | Back to call | Retour à l'appel |  |
| 125 | `callGameOnCall` | On a call with {name} | En appel avec {name} |  |
| 126 | `callGameFailed` | That didn't work. Try again. | Ça n'a pas fonctionné. Réessayez. |  |
| 127 | `callGameCancel` | Cancel | Annuler |  |
| 128 | `push: game_now.found` (title / body) | Someone's ready to play / Open Twinnin to decide. | Une personne est prête à jouer / Ouvrez Twinnin pour décider. | Names nobody and no game, by design. |

## Batch 7 — Admin console: invitations panel and step errors (23)

Added 2026-11-26. Operator-facing only.

| # | Key | English | French (draft) | Suggestion |
|---|---|---|---|---|
| 129 | `navInvitations` | Invitations | Invitations | |
| 130 | `invTitle` | Closed-beta invitations | Invitations à la bêta fermée | |
| 131 | `invIntro` | Each invitation admits one person to one jurisdiction. Its link is shown ONCE, when issued: send it to that person only, through an approved channel, and never paste it into a case, a ticket or a log. | Chaque invitation admet une personne dans une juridiction. Son lien n'est affiché qu'UNE fois, à l'émission : envoyez-le uniquement à cette personne, par un canal approuvé, et ne le collez jamais dans une demande, un billet ou un journal. | |
| 132 | `invIssueTitle` | Issue an invitation | Émettre une invitation | |
| 133 | `invJurisdiction` | Jurisdiction | Juridiction | |
| 134 | `invExpires` | Expires | Expiration | |
| 135 | `invDecision` | Decision reference | Référence de la décision | |
| 136 | `invIssue` | Issue invitation | Émettre l'invitation | |
| 137 | `invIssued` | Invitation link path (shown once; add the deployment's invitation host): | Chemin du lien d'invitation (affiché une seule fois; ajoutez l'hôte d'invitation du déploiement) : | |
| 138 | `invNone` | No invitations yet. | Aucune invitation pour l'instant. | |
| 139 | `colJurisdiction` | Jurisdiction | Juridiction | |
| 140 | `colExpires` | Expires | Expiration | |
| 141 | `colInvState` | State | État | |
| 142 | `invRevoke` | Revoke | Révoquer | |
| 143 | `invRevokeReason` | Reason for revoking (operators only) | Motif de la révocation (opérateurs seulement) | |
| 144 | `errSwitchedOff` | This step is switched off until a recorded decision turns it on. | Cette étape est désactivée jusqu'à ce qu'une décision consignée l'active. | |
| 145 | `errVerificationRequired` | Record an identity verification on this case first. | Consignez d'abord une vérification d'identité dans cette demande. | |
| 146 | `errLinkUnavailable` | No export link can be issued right now. | Aucun lien d'exportation ne peut être émis pour le moment. | |
| 147 | `errInvitationRefused` | The invitation was refused. Check the jurisdiction and the expiry. | L'invitation a été refusée. Vérifiez la juridiction et l'expiration. | |
| 148 | `invStates.active` | Active | Active | |
| 149 | `invStates.revoked` | Revoked | Révoquée | |
| 150 | `invStates.redeemed` | Used | Utilisée | |
| 151 | `invStates.expired` | Expired | Expirée | |
