:- module(base_faits_dynamique, [
    vol/3,
    present/3,
    sans_argent/1,
    jaloux/2,
    non_present/3,
    non_sans_argent/1,
    non_jaloux/2,
    charger_faits_initiaux/0
]).

/** <module> Base de faits dynamique
 *
 *  Faits stockes comme predicats dynamiques (modifiables a l'execution
 *  via assertz/retract), initialises au chargement depuis
 *  faits_inspecteur.pl. Le moteur d'inference (regles_inspecteur.pl)
 *  ne connait que cette API : on peut editer les faits sans toucher
 *  aux regles.
 *
 *  Les predicats non_present/3, non_sans_argent/1 et non_jaloux/2
 *  expriment des faits negatifs etablis lors de l'interrogatoire
 *  (reponses "non") : ils invalident le fait positif correspondant
 *  dans les deductions.
 */

:- dynamic vol/3.
:- dynamic present/3.
:- dynamic sans_argent/1.
:- dynamic jaloux/2.
:- dynamic non_present/3.
:- dynamic non_sans_argent/1.
:- dynamic non_jaloux/2.

:- use_module(faits_inspecteur, []).

%% charger_faits_initiaux/0 : vide la base (positifs et negatifs)
%  et recharge les faits d'origine.
charger_faits_initiaux :-
    retractall(vol(_, _, _)),
    retractall(present(_, _, _)),
    retractall(sans_argent(_)),
    retractall(jaloux(_, _)),
    retractall(non_present(_, _, _)),
    retractall(non_sans_argent(_)),
    retractall(non_jaloux(_, _)),
    forall(faits_inspecteur:vol(Victime, Jour, Lieu),
           assertz(vol(Victime, Jour, Lieu))),
    forall(faits_inspecteur:present(Personne, Lieu, Jour),
           assertz(present(Personne, Lieu, Jour))),
    forall(faits_inspecteur:sans_argent(Personne),
           assertz(sans_argent(Personne))),
    forall(faits_inspecteur:jaloux(Personne, Cible),
           assertz(jaloux(Personne, Cible))).

:- initialization(charger_faits_initiaux).
