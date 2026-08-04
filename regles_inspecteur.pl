:- module(regles_inspecteur, [
    a_pu_voler/2,
    suspect/1
]).

:- use_module(faits_inspecteur).

/** <module> Moteur d'inférence - Détermination des suspects
 *
 *  Ce module ne connaît que l'API exportée par faits_inspecteur
 *  (vol/3, present/3, sans_argent/1, jaloux/2). Il ignore comment
 *  ces faits sont stockés : on pourrait les remplacer par une base
 *  de données sans toucher à ce fichier.
 */

%% a_pu_voler(?Personne, ?Victime) is nondet.
%  Personne avait un mobile ou moyen de voler Victime.
a_pu_voler(Personne, _Victime) :-
    sans_argent(Personne).
a_pu_voler(Personne, Victime) :-
    jaloux(Personne, Victime).

%% suspect(?X) is nondet.
%  X est suspect s'il était présent sur les lieux du vol,
%  qu'il avait un mobile, et qu'il n'est pas la victime.
suspect(X) :-
    vol(Victime, Jour, Lieu),
    present(X, Lieu, Jour),
    a_pu_voler(X, Victime),
    X \= Victime.
