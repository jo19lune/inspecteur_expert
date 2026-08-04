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
 */

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_parameters)).

:- use_module(base_faits_dynamique).
:- use_module(regles_inspecteur).

:- http_handler('/', page_accueil, []).
:- http_handler('/api/faits', lister_faits, []).
:- http_handler('/api/personnes', lister_personnes, []).
:- http_handler('/api/enquete', lancer_enquete, []).
:- http_handler('/api/explication', explication_requete, []).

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
    set_stream(current_output, encoding(octet)),
    format('~s', [Codes]).

% ============ Affichage des faits ============

%% lister_faits/1 : GET /api/faits
lister_faits(_Request) :-
    findall(_{victime: V, jour: J, lieu: L}, vol(V, J, L), Vols),
    findall(_{personne: P, lieu: L, jour: J}, present(P, L, J), Presences),
    findall(_{personne: P}, sans_argent(P), SansArgent),
    findall(_{personne: P, cible: C}, jaloux(P, C), Jaloux),
    reply_json(_{vols: Vols, presences: Presences,
                 sans_argent: SansArgent, jaloux: Jaloux}).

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
