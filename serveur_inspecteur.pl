:- module(serveur_inspecteur, []).

/** <module> Interface web de l'inspecteur (serveur HTTP)
 *
 *  Lancer :  swipl serveur_inspecteur.pl
 *  Ouvrir :  http://localhost:4000/
 *
 *  Fonctionnalites :
 *    - Affichage des faits          : GET  /api/faits, /api/personnes
 *    - Lancement de l'enquete       : GET  /api/enquete
 *    - Explication du raisonnement  : GET  /api/explication?nom=Personne
 *    - Edition des faits            : POST /api/faits/ajouter,
 *                                           /api/faits/retirer,
 *                                           /api/faits/reinitialiser
 *    - Interrogatoire (coupable)    : GET  /api/interrogatoire
 *                                           POST /api/interrogatoire/repondre
 */

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_parameters)).

:- use_module(base_faits_dynamique).
:- use_module(regles_inspecteur).

:- dynamic question_ignore/1.

:- http_handler('/', page_accueil, []).
:- http_handler('/api/faits', lister_faits, []).
:- http_handler('/api/faits/ajouter', ajouter_fait, []).
:- http_handler('/api/faits/retirer', retirer_fait, []).
:- http_handler('/api/faits/reinitialiser', reinitialiser_faits, []).
:- http_handler('/api/personnes', lister_personnes, []).
:- http_handler('/api/enquete', lancer_enquete, []).
:- http_handler('/api/explication', explication_requete, []).
:- http_handler('/api/interrogatoire', etat_interrogatoire_requete, []).
:- http_handler('/api/interrogatoire/repondre', repondre_interrogatoire, []).

:- initialization(main).

%% main/0 : initialise la base de faits puis demarre le serveur (port 4000).
main :-
    charger_faits_initiaux,
    format("Serveur de l'inspecteur demarre sur http://localhost:4000/~n"),
    http_server(http_dispatch, [port(4000)]),
    repeat,
    catch(sleep(31536000), _, true),
    fail.

% ============ Pages ============

%% page_accueil/1 : sert l'interface web (page_inspecteur.html).
%  Remarque : on evite http_reply_file/3, bugue dans SWI-Prolog 10.0.2
%  (erreur http_header:content_length/4 dans send_error). On repond
%  comme reply_json/1 : en-tetes CGI puis contenu sur current_output.
%  La lecture se fait en binaire (listes d'octets) pour pouvoir fournir
%  un Content-Length exact (le fichier est en UTF-8) et conserver
%  le keep-alive de la connexion.
page_accueil(_Request) :-
    read_file_to_codes('page_inspecteur.html', Codes, [encoding(octet)]),
    length(Codes, Longueur),
    format('Content-type: text/html; charset=UTF-8~nContent-length: ~d~n~n', [Longueur]),
    format('~s', [Codes]).

% ============ Affichage des faits ============

%% lister_faits/1 : GET /api/faits
lister_faits(_Request) :-
    findall(_{victime: V, jour: J, lieu: L}, vol(V, J, L), Vols),
    findall(_{personne: P, lieu: L, jour: J}, present(P, L, J), Presences),
    findall(_{personne: P}, sans_argent(P), SansArgent),
    findall(_{personne: P, cible: C}, jaloux(P, C), Jaloux),
    findall(_{personne: P, lieu: L, jour: J}, non_present(P, L, J), NonPresences),
    findall(_{personne: P}, non_sans_argent(P), NonSansArgent),
    findall(_{personne: P, cible: C}, non_jaloux(P, C), NonJaloux),
    findall(Question, (question_ignore(Q), term_string(Q, Question)), Ignorees),
    reply_json(_{vols: Vols, presences: Presences,
                 sans_argent: SansArgent, jaloux: Jaloux,
                 non_presences: NonPresences,
                 non_sans_argent: NonSansArgent,
                 non_jaloux: NonJaloux,
                 questions_ignorees: Ignorees}).

%% lister_personnes/1 : GET /api/personnes (liste dedoublonnee).
lister_personnes(_Request) :-
    (   setof(P, personne_mentionnee(P), Personnes)
    ->  reply_json(_{personnes: Personnes})
    ;   reply_json(_{personnes: []})
    ).

personne_mentionnee(P) :-
    (   vol(P, _, _)
    ;   present(P, _, _)
    ;   sans_argent(P)
    ;   jaloux(P, _)
    ;   jaloux(_, P)
    ).

% ============ Edition des faits ============

%% ajouter_fait/1 : POST /api/faits/ajouter
%  Remarque : structure if_else chainee (Cond1 -> A ; Cond2 -> B ; ...).
%  La forme equivalente avec une disjonction multiple avant (->)/2
%  (( A ; B ; C ; D -> X ; Y )) fait crasher le worker HTTP en
%  SWI-Prolog 10.0.2 (connexion fermee sans reponse).
ajouter_fait(Request) :-
    http_parameters(Request,
                    [ type(Type, []),
                      victime(Victime, [default('')]),
                      jour(Jour, [default('')]),
                      lieu(Lieu, [default('')]),
                      personne(Personne, [default('')]),
                      cible(Cible, [default('')])
                    ]),
    (   Type == vol, Victime \= '', Jour \= '', Lieu \= ''
    ->  assertz(vol(Victime, Jour, Lieu)),
        reply_json(_{ok: true})
    ;   Type == present, Personne \= '', Lieu \= '', Jour \= ''
    ->  retractall(non_present(Personne, Lieu, Jour)),
        assertz(present(Personne, Lieu, Jour)),
        reply_json(_{ok: true})
    ;   Type == sans_argent, Personne \= ''
    ->  retractall(non_sans_argent(Personne)),
        assertz(sans_argent(Personne)),
        reply_json(_{ok: true})
    ;   Type == jaloux, Personne \= '', Cible \= ''
    ->  retractall(non_jaloux(Personne, Cible)),
        assertz(jaloux(Personne, Cible)),
        reply_json(_{ok: true})
    ;   reply_json(_{ok: false,
                     erreur: 'Parametres invalides ou incomplets.'})
    ).

%% retirer_fait/1 : POST /api/faits/retirer
retirer_fait(Request) :-
    http_parameters(Request,
                    [ type(Type, []),
                      victime(Victime, [default('')]),
                      jour(Jour, [default('')]),
                      lieu(Lieu, [default('')]),
                      personne(Personne, [default('')]),
                      cible(Cible, [default('')])
                    ]),
    (   Type == vol, retract(vol(Victime, Jour, Lieu))
    ->  reply_json(_{ok: true})
    ;   Type == present, retract(present(Personne, Lieu, Jour))
    ->  retractall(non_present(Personne, Lieu, Jour)),
        retractall(question_ignore(present(Personne, Lieu, Jour))),
        reply_json(_{ok: true})
    ;   Type == sans_argent, retract(sans_argent(Personne))
    ->  retractall(non_sans_argent(Personne)),
        retractall(question_ignore(sans_argent(Personne))),
        reply_json(_{ok: true})
    ;   Type == jaloux, retract(jaloux(Personne, Cible))
    ->  retractall(non_jaloux(Personne, Cible)),
        retractall(question_ignore(jaloux(Personne, Cible))),
        reply_json(_{ok: true})
    ;   reply_json(_{ok: false, erreur: 'Fait introuvable dans la base.'})
    ).

%% reinitialiser_faits/1 : POST /api/faits/reinitialiser
reinitialiser_faits(_Request) :-
    charger_faits_initiaux,
    retractall(question_ignore(_)),
    reply_json(_{ok: true}).

% ============ Enquete ============

%% lancer_enquete/1 : GET /api/enquete
%  Fait tourner le moteur d'inference et renvoie les suspects
%  accompagnes de leur justification.
lancer_enquete(_Request) :-
    findall(_{nom: X,
              victime: Victime,
              jour: Jour,
              lieu: Lieu,
              mobiles: Mobiles},
            justification_json(X, Victime, Jour, Lieu, Mobiles),
            Suspects),
    reply_json(_{suspects: Suspects}).

%% justification_json/5 : comme justification/5, mais les mobiles sont
%  convertis en chaines de caracteres (requis par le JSON).
justification_json(X, Victime, Jour, Lieu, Mobiles) :-
    justification(X, Victime, Jour, Lieu, Termes),
    maplist(term_string, Termes, Mobiles).

% ============ Explication du raisonnement ============

%% explication_requete/1 : GET /api/explication?nom=Personne
%  Explique pas a pas, vol par vol, pourquoi Personne est (ou non)
%  suspecte : presence sur les lieux, chaque mobile teste avec son
%  resultat, exclusion eventuelle de la victime.
explication_requete(Request) :-
    http_parameters(Request, [nom(Nom, [default('')])]),
    (   Nom == ''
    ->  reply_json(_{ok: false, erreur: 'Parametre nom manquant.'})
    ;   (   personne_mentionnee(Nom)
        ->  explication_personne(Nom, Conclusion, Etapes),
            reply_json(_{nom: Nom, conclusion: Conclusion, etapes: Etapes})
        ;   reply_json(_{ok: false,
                         erreur: 'Personne inconnue de la base de faits.'})
        )
    ).

%% explication_personne(+Personne, -Conclusion, -Etapes) is det.
%  Conclusion = suspect | non_suspect ; Etapes = liste d'explications
%  elementaires (une par vol de la base).
explication_personne(Personne, Conclusion, Etapes) :-
    findall(Etape, explication_etape(Personne, Etape), Etapes),
    (   member(Etape, Etapes),
        get_dict(suspect, Etape, true)
    ->  Conclusion = suspect
    ;   Conclusion = non_suspect
    ).

%% explication_etape(+Personne, -Etape) is nondet.
%  Etape = _{vol, present, mobiles, exclu_victime, suspect} pour
%  chaque vol de la base.
explication_etape(Personne, Etape) :-
    vol(Victime, Jour, Lieu),
    Vol = _{victime: Victime, jour: Jour, lieu: Lieu},
    (   present(Personne, Lieu, Jour),
        \+ non_present(Personne, Lieu, Jour)
    ->  (   sans_argent(Personne),
            \+ non_sans_argent(Personne)
        ->  RetSansArgent = true
        ;   RetSansArgent = false
        ),
        (   jaloux(Personne, Victime),
            \+ non_jaloux(Personne, Victime)
        ->  RetJaloux = true
        ;   RetJaloux = false
        ),
        term_string(jaloux_de(Victime), MobileJaloux),
        (   Personne \= Victime -> Exclu = false
        ;   Exclu = true
        ),
        (   ( RetSansArgent == true ; RetJaloux == true ),
            Exclu == false
        ->  Suspect = true
        ;   Suspect = false
        ),
        Etape = _{vol: Vol,
                  present: true,
                  mobiles: [ _{mobile: "sans_argent", retenu: RetSansArgent},
                             _{mobile: MobileJaloux, retenu: RetJaloux} ],
                  exclu_victime: Exclu,
                  suspect: Suspect}
    ;   Etape = _{vol: Vol,
                  present: false,
                  mobiles: [],
                  exclu_victime: false,
                  suspect: false}
    ).

% ============ Interrogatoire ============

%% etat_interrogatoire_requete/1 : GET /api/interrogatoire
%  Etat courant de l'interrogatoire : suspects actuels, prochaine
%  question pertinente (ou conclusion).
etat_interrogatoire_requete(_Request) :-
    etat_interrogatoire(Etat),
    reply_json(Etat).

%% etat_interrogatoire(-Etat) is det.
%  Etat = _{suspects, question, restantes, conclusion}.
%  - suspects    : liste des suspects actuels (avec justification)
%  - question    : prochaine question pertinente, ou null
%  - restantes   : nombre de questions pertinentes restantes
%  - conclusion  : null si question restante ; sinon
%    _{statut: coupable, ...} si un seul suspect,
%    _{statut: aucun_suspect} si personne,
%    _{statut: non_concluant, suspects: ...} sinon.
etat_interrogatoire(_{suspects: Suspects,
                      question: Question,
                      restantes: Restantes,
                      conclusion: Conclusion}) :-
    findall(_{nom: X, victime: V, jour: J, lieu: L, mobiles: Ms},
            justification_json(X, V, J, L, Ms),
            Suspects),
    questions_triees(Questions),
    length(Questions, Restantes),
    (   Questions = [Q | _]
    ->  question_json(Q, Question),
        Conclusion = null
    ;   Question = null,
        (   Suspects = [S]
        ->  Conclusion = _{statut: coupable,
                           nom: S.nom,
                           victime: S.victime,
                           jour: S.jour,
                           lieu: S.lieu,
                           mobiles: S.mobiles}
        ;   Suspects == []
        ->  Conclusion = _{statut: aucun_suspect}
        ;   Conclusion = _{statut: non_concluant, suspects: Suspects}
        )
    ).

%% questions_triees(-Questions) is det.
%  Toutes les questions pertinentes, triees par ordre de priorite :
%  d'abord celles qui concernent les suspects actuels, puis par type
%  (presence, mobile 1, mobile 2), puis par personne.
questions_triees(Questions) :-
    findall(Q, question_pertinente(Q), Questions0),
    predsort(compare_question, Questions0, Questions).

compare_question(Delta, A, B) :-
    cle_question(A, KA),
    cle_question(B, KB),
    compare(Delta, KA, KB).

cle_question(present(P, L, J), k(Prio, 0, P, L, J)) :- priorite(P, Prio).
cle_question(sans_argent(P),  k(Prio, 1, P, '', '')) :- priorite(P, Prio).
cle_question(jaloux(P, V),    k(Prio, 2, P, V, ''))  :- priorite(P, Prio).

priorite(P, 0) :- suspect(P).
priorite(P, 1) :- \+ suspect(P).

%% question_pertinente(?Question) is nondet.
%  Question = present(P, L, J) | sans_argent(P) | jaloux(P, V).
%  Une question est pertinente si elle porte sur un fait encore
%  inconnu (ni affirme, ni nie, ni ignoree) dont la reponse pourrait
%  faire entrer ou sortir quelqu'un de la liste des suspects.
question_pertinente(present(P, L, J)) :-
    vol(V, J, L),
    personne_mentionnee(P),
    \+ present(P, L, J),
    \+ non_present(P, L, J),
    \+ question_ignore(present(P, L, J)),
    a_pu_voler(P, V).
question_pertinente(sans_argent(P)) :-
    personne_mentionnee(P),
    \+ sans_argent(P),
    \+ non_sans_argent(P),
    \+ question_ignore(sans_argent(P)),
    present(P, L, J),
    vol(V, J, L),
    P \= V.
question_pertinente(jaloux(P, V)) :-
    personne_mentionnee(P),
    vol(V, Jour, Lieu),
    P \= V,
    \+ jaloux(P, V),
    \+ non_jaloux(P, V),
    \+ question_ignore(jaloux(P, V)),
    present(P, Lieu, Jour).

%% question_json(+Question, -Dict) is det.
%  Convertit une question en dict JSON avec un libelle en francais.
question_json(present(P, L, J), _{type: present, personne: P,
                                 lieu: L, jour: J, texte: Texte}) :-
    format(string(Texte),
           "~w etait-il present a ~w le ~w ?", [P, L, J]).
question_json(sans_argent(P), _{type: sans_argent, personne: P,
                                texte: Texte}) :-
    format(string(Texte), "~w etait-il sans argent ?", [P]).
question_json(jaloux(P, V), _{type: jaloux, personne: P,
                              cible: V, texte: Texte}) :-
    format(string(Texte), "~w etait-il jaloux de ~w ?", [P, V]).

%% repondre_interrogatoire/1 : POST /api/interrogatoire/repondre
%  Parametres : type, personne, reponse=oui|non|nsp,
%  plus lieu/jour (type=present) ou cible (type=jaloux).
%  - oui : le fait est affirme (assertz)
%  - non : le fait est nie (fait negatif non_*)
%  - nsp : la question est ignoree (pas de re-posage)
repondre_interrogatoire(Request) :-
    http_parameters(Request,
                    [ type(Type, []),
                      personne(Personne, []),
                      lieu(Lieu, [default('')]),
                      jour(Jour, [default('')]),
                      cible(Cible, [default('')]),
                      reponse(Reponse, [])
                    ]),
    (   Reponse == oui, enregistrer_oui(Type, Personne, Lieu, Jour, Cible)
    ->  etat_interrogatoire(Etat),
        reply_json(Etat)
    ;   Reponse == non, enregistrer_non(Type, Personne, Lieu, Jour, Cible)
    ->  etat_interrogatoire(Etat),
        reply_json(Etat)
    ;   Reponse == nsp, enregistrer_nsp(Type, Personne, Lieu, Jour, Cible)
    ->  etat_interrogatoire(Etat),
        reply_json(Etat)
    ;   reply_json(_{ok: false,
                     erreur: 'Reponse ou parametres invalides.'})
    ).

enregistrer_oui(present, P, L, J, _) :-
    L \= '', J \= '',
    retractall(non_present(P, L, J)),
    assertz(present(P, L, J)).
enregistrer_oui(sans_argent, P, _, _, _) :-
    retractall(non_sans_argent(P)),
    assertz(sans_argent(P)).
enregistrer_oui(jaloux, P, _, _, C) :-
    C \= '',
    retractall(non_jaloux(P, C)),
    assertz(jaloux(P, C)).
enregistrer_non(present, P, L, J, _) :-
    L \= '', J \= '',
    retractall(present(P, L, J)),
    retractall(non_present(P, L, J)),
    assertz(non_present(P, L, J)).
enregistrer_non(sans_argent, P, _, _, _) :-
    retractall(sans_argent(P)),
    retractall(non_sans_argent(P)),
    assertz(non_sans_argent(P)).
enregistrer_non(jaloux, P, _, _, C) :-
    C \= '',
    retractall(jaloux(P, C)),
    retractall(non_jaloux(P, C)),
    assertz(non_jaloux(P, C)).
enregistrer_nsp(present, P, L, J, _) :-
    L \= '', J \= '',
    retractall(present(P, L, J)),
    retractall(non_present(P, L, J)),
    assertz(question_ignore(present(P, L, J))).
enregistrer_nsp(sans_argent, P, _, _, _) :-
    retractall(sans_argent(P)),
    retractall(non_sans_argent(P)),
    assertz(question_ignore(sans_argent(P))).
enregistrer_nsp(jaloux, P, _, _, C) :-
    C \= '',
    retractall(jaloux(P, C)),
    retractall(non_jaloux(P, C)),
    assertz(question_ignore(jaloux(P, C))).
