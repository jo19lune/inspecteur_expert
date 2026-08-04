:- use_module(regles_inspecteur).

/** <module> Point d'entrée - Enquête de l'inspecteur
 *
 *  Lancer avec :  swipl main_inspecteur.pl
 *  (le prédicat main/0 s'exécute automatiquement grâce à initialization/1)
 *
 *  Pour interroger manuellement depuis le toplevel :
 *    ?- consult('main_inspecteur.pl').
 *    ?- suspect(X).
 */

:- initialization(main).

main :-
    format("=== Enquête : recherche des suspects ===~n"),
    findall(X, suspect(X), Suspects),
    ( Suspects == []
    -> format("Aucun suspect trouvé.~n")
    ;  format("Suspect(s) identifie(s) : ~w~n", [Suspects])
    ).
