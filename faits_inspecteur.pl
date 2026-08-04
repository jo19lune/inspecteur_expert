:- module(faits_inspecteur, [
    vol/3,
    present/3,
    sans_argent/1,
    jaloux/2
]).

/** <module> Base de faits - Enquête policière
 *
 *  Ce module contient UNIQUEMENT les faits observés :
 *  vols commis, présences des suspects, mobiles possibles.
 *  Aucune règle de déduction ici (voir regles_inspecteur.pl).
 */

%% vol(?Victime, ?Jour, ?Lieu) is nondet.
%  Un vol a été commis contre Victime, Jour, à Lieu.
vol(tsiry_elias, lundi,  emit).
vol(vonjy_herizo, mardi, bar).
vol(larissa,      jeudi, stade_ampasambazaha).

%% present(?Personne, ?Lieu, ?Jour) is nondet.
%  Personne a été vue à Lieu le Jour donné.
present(clairio,      bar,  mercredi).
present(vonjy_herizo, bar,  mardi).
present(angelo,       emit, lundi).

%% sans_argent(?Personne) is nondet.
%  Personne est connue pour être sans argent (mobile de vol).
sans_argent(clairio).

%% jaloux(?Personne, ?Cible) is nondet.
%  Personne est jalouse de Cible (mobile de vol).
jaloux(angelo, tsiry_elias).
