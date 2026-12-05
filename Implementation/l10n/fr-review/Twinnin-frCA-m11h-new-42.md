# fr-CA — the 42 new strings for editorial approval (M11-H, 2026-11-26)

**Separate from the 109 already approved and imported** (`Twinnin-frCA-M11H-FINAL-APPROVED-109.xlsx`).
These are Claude DRAFTS; none is approved or in the ledger. Reply with “approved”, or “approved except N: <French>”.
Placeholders (`{name}`, `{game}`, `{reaction}`) must stay exactly as written.

| # | Key | English | French (draft) | Note |
|---|---|---|---|---|
| 1 | `app:reactionSurprised` | That surprised me | Ça me surprend | Avoids gender agreement (« Ça m’a surpris·e »). |
| 2 | `app:reactionSeeYourPoint` | I see your point | Je vois ce que tu veux dire | Player to player, so « tu »; the app otherwise says « vous » to the user. |
| 3 | `app:reactionKeepGoing` | Let's keep going | On continue |  |
| 4 | `app:reactionWasFun` | That was fun | C’était amusant |  |
| 5 | `app:reactionsCaption` | React | Réagir | Label of the React control. |
| 6 | `app:reactionTheirs` | {name}: {reaction} | {name} : {reaction} |  |
| 7 | `app:reactionFailed` | Your reaction didn't send. Try again. | Votre réaction n’a pas été envoyée. Réessayez. |  |
| 8 | `app:callGamePlay` | Play a game | Jouer à un jeu |  |
| 9 | `app:callGameChoose` | Choose a game to play together | Choisissez un jeu à faire ensemble |  |
| 10 | `app:callGameInvited` | {name} wants to play {game} | {name} aimerait jouer à {game} |  |
| 11 | `app:callGameAccept` | Play | Jouer |  |
| 12 | `app:callGameDecline` | Not now | Pas maintenant |  |
| 13 | `app:callGameSent` | Invitation sent: {game} | Invitation envoyée : {game} |  |
| 14 | `app:callGameContinue` | Continue {game} | Reprendre {game} |  |
| 15 | `app:callGameBackToCall` | Back to call | Retour à l’appel |  |
| 16 | `app:callGameOnCall` | On a call with {name} | En appel avec {name} |  |
| 17 | `app:callGameFailed` | That didn't work. Try again. | Ça n’a pas fonctionné. Réessayez. |  |
| 18 | `app:callGameCancel` | Cancel | Annuler |  |
| 19 | `admin:navInvitations` | Invitations | Invitations |  |
| 20 | `admin:invTitle` | Closed-beta invitations | Invitations à la bêta fermée |  |
| 21 | `admin:invIntro` | Each invitation admits one person to one jurisdiction. Its link is shown ONCE, when issued: send it to that person only, through an approved channel, and never paste it into a case, a ticket or a log. | Chaque invitation admet une personne dans une juridiction. Son lien n’est affiché qu’UNE fois, à l’émission : envoyez-le uniquement à cette personne, par un canal approuvé, et ne le collez jamais dans une demande, un billet ou un journal. |  |
| 22 | `admin:invIssueTitle` | Issue an invitation | Émettre une invitation |  |
| 23 | `admin:invJurisdiction` | Jurisdiction | Juridiction |  |
| 24 | `admin:invExpires` | Expires | Expiration |  |
| 25 | `admin:invDecision` | Decision reference | Référence de la décision |  |
| 26 | `admin:invIssue` | Issue invitation | Émettre l’invitation |  |
| 27 | `admin:invIssued` | Invitation link path (shown once; add the deployment's invitation host): | Chemin du lien d’invitation (affiché une seule fois; ajoutez l’hôte d’invitation du déploiement) : |  |
| 28 | `admin:invNone` | No invitations yet. | Aucune invitation pour l’instant. |  |
| 29 | `admin:colJurisdiction` | Jurisdiction | Juridiction |  |
| 30 | `admin:colExpires` | Expires | Expiration |  |
| 31 | `admin:colInvState` | State | État |  |
| 32 | `admin:invRevoke` | Revoke | Révoquer |  |
| 33 | `admin:invRevokeReason` | Reason for revoking (operators only) | Motif de la révocation (opérateurs seulement) |  |
| 34 | `admin:errSwitchedOff` | This step is switched off until a recorded decision turns it on. | Cette étape est désactivée jusqu’à ce qu’une décision consignée l’active. |  |
| 35 | `admin:errVerificationRequired` | Record an identity verification on this case first. | Consignez d’abord une vérification d’identité dans cette demande. |  |
| 36 | `admin:errLinkUnavailable` | No export link can be issued right now. | Aucun lien d’exportation ne peut être émis pour le moment. |  |
| 37 | `admin:errInvitationRefused` | The invitation was refused. Check the jurisdiction and the expiry. | L’invitation a été refusée. Vérifiez la juridiction et l’expiration. |  |
| 38 | `admin:invStates.active` | Active | Active |  |
| 39 | `admin:invStates.revoked` | Revoked | Révoquée |  |
| 40 | `admin:invStates.redeemed` | Used | Utilisée |  |
| 41 | `admin:invStates.expired` | Expired | Expirée |  |
| 42 | `push:game_now.found` (title / body) | Someone's ready to play / Open Twinnin to decide. | Une personne est prête à jouer / Ouvrez Twinnin pour décider. | A database notification template, not an app string. Names nobody and no game. |
