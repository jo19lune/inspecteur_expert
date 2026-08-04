:- module(regles_inspecteur, [
    a_pu_voler/2,
    suspect/1,
    mobile_pour/3,
    justification/5
]).

:- use_module(base_faits_dynamique).

/** <module> Moteur d'inference - Determination des suspects
 *
 *  Ce module ne connait que l'API exportee par base_faits_dynamique
 *  (vol/3, present/3, sans_argent/1, jaloux/2) et ignore comment ces
 *  faits sont stockes : dynamiques, ils peuvent etre edites a
 *  l'execution sans toucher a ce fichier.
 */

%% a_pu_voler(?Personne, ?Victime) is nondet.
%  Personne avait un mobile ou moyen de voler Victime.
a_pu_voler(Personne, Victime) :-
    mobile_pour(Personne, Victime, _).

%% mobile_pour(?Personne, ?Victime, ?Mobile) is nondet.
%  Mobile dont Personne dispose pour voler Victime :
%  sans_argent/1 (mobile 1) ou jaloux/2 (mobile 2).
%  Un fait negatif (non_*) etabli a l'interrogatoire invalide le mobile.
mobile_pour(Personne, _Victime, sans_argent) :-
    sans_argent(Personne),
    \+ non_sans_argent(Personne).
mobile_pour(Personne, Victime, jaloux_de(Victime)) :-
    jaloux(Personne, Victime),
    \+ non_jaloux(Personne, Victime).

%% suspect(?X) is nondet.
%  X est suspect s'il etait present sur les lieux du vol,
%  qu'il avait un mobile, et qu'il n'est pas la victime.
suspect(X) :-
    vol(Victime, Jour, Lieu),
    present(X, Lieu, Jour),
    \+ non_present(X, Lieu, Jour),
    a_pu_voler(X, Victime),
    X \= Victime.

%% justification(?Suspect, ?Victime, ?Jour, ?Lieu, ?Mobiles) is nondet.
%  Comme suspect/1, mais retourne aussi la liste des mobiles
%  retenus, pour expliquer le raisonnement.
justification(X, Victime, Jour, Lieu, Mobiles) :-
    vol(Victime, Jour, Lieu),
    present(X, Lieu, Jour),
    \+ non_present(X, Lieu, Jour),
    X \= Victime,
    findall(Mobile, mobile_pour(X, Victime, Mobile), Mobiles),
    Mobiles \= [].
