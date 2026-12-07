# About the Project

## Project Overview

This project is a **2D football management simulation** inspired by
games such as *Super Soccer Champs*. It puts the player in the role of a
football manager rather than an on-field controller.

The manager builds and manages a team, chooses the starting lineup, sets
formations and tactical instructions, prepares players, and makes
strategic decisions. During matches, the footballers control themselves:
they perceive the game, make decisions, coordinate with teammates, and
execute actions independently.

The central idea is:

> **You manage the team. The players play the football.**

The experience should make the user feel responsible for the team's
performances while allowing them to watch their football philosophy take
shape on the pitch.

## Core Vision

Create an engaging football management game in which matches feel like
actual football rather than a collection of scripted movements.

Every footballer should behave like an individual with their own
abilities, mentality, awareness, and decision-making. At the same time,
all players should understand and respond to their team's shared
tactics.

The quality of a team should be reflected in how it plays---not only in
player speed or shooting accuracy. Strong teams should demonstrate
better positioning, anticipation, decision-making, movement off the
ball, defensive organisation, and coordination. Weaker teams should make
more mistakes, react later, leave spaces, and struggle to execute
complex tactics.

Different teams should also be capable of developing recognisable
playing styles, such as possession-based football, fast
counterattacking, physical play, or disciplined defending.

## The Player's Role: Manager Only

The user does not directly control footballers during a match.

The manager's responsibilities include:

-   Selecting the starting eleven and substitutes.
-   Choosing formations and player roles.
-   Setting the team's mentality and playing style.
-   Giving attacking and defensive instructions.
-   Setting pressing, defensive-line, width, and passing preferences.
-   Preparing and developing players through training.
-   Monitoring fitness, fatigue, morale, confidence, and performance.
-   Making tactical changes during matches.
-   Reviewing match statistics and results.
-   Building and managing the club over the course of a career.

Managerial instructions establish priorities and structure. They do not
dictate every movement or action. Players interpret those instructions
and make their own decisions based on the situation.

## Autonomous Footballer AI

Each footballer is an autonomous agent with an individual
decision-making system. The intended architecture combines:

-   **Perception:** Detecting the ball, teammates, opponents, available
    space, pressure, passing lanes, the goal, and pitch boundaries.
-   **Utility AI:** Evaluating possible actions and choosing the most
    useful action for the current situation.
-   **Finite State Machine (FSM):** Managing the execution of
    behaviours, such as moving, controlling the ball, passing, shooting,
    tackling, or recovering position.
-   **Attributes and abilities:** Defining how well a player can perform
    actions, including passing, shooting, dribbling, ball control,
    tackling, positioning, vision, pace, stamina, strength, and
    composure.
-   **Personality and mentality:** Influencing how a player approaches
    decisions---for example, whether they are creative, aggressive,
    cautious, team-oriented, determined, or composed.
-   **Tactical awareness:** Helping players interpret their roles,
    formation, and the manager's instructions.
-   **Memory and learning:** Supporting development of tactical
    familiarity, teammate understanding, opponent familiarity,
    confidence, and performance history.
-   **Action execution:** Turning decisions into movement and football
    actions.
-   **Team coordination:** Supporting collective behaviours such as
    pressing, covering, support runs, overlaps, defensive shape, and
    passing combinations.

The system separates three important concepts:

-   **Intelligence:** What should I do?
-   **Ability:** How well can I do it?
-   **Mentality:** How do I approach the situation?

For example, a player may recognise an opportunity for a through-ball
and understand that passing is the best decision. Their passing ability
affects the quality of execution, while confidence or personality may
affect whether they attempt it.

Players should continually reassess their decisions as the match
changes. Their behaviour must emerge from the game situation, their own
characteristics, and the team's tactical instructions---not from fixed
scripted sequences.

## Team Tactics and Coordination

The game must treat a team as more than eleven unrelated individual
agents. Each player makes independent decisions while contributing to a
shared team structure.

The manager can influence how the team behaves through:

-   Formation and player roles.
-   Attacking and defensive mentality.
-   Passing and build-up style.
-   Attacking approach and width.
-   Pressing intensity.
-   Defensive line and compactness.
-   Individual player instructions.

Tactics influence players' positioning priorities and the utility of
different actions. Players still retain freedom to interpret situations
and react to events.

Tactical familiarity should improve how reliably players understand and
execute the team's approach over time. Team coordination should be
visible through behaviours such as creating passing options, covering
teammates, moving as a defensive unit, and pressing together.

## Match Experience

Matches are presented from a 2D top-down perspective. The user watches
the players compete and can make strategic adjustments without taking
direct control of any footballer.

The match experience should include:

-   Two teams playing independently.
-   Ball movement and possession.
-   Passing, shooting, dribbling, tackling, and defending.
-   Goalkeepers and goal-scoring.
-   Off-ball movement and team coordination.
-   A match clock, score, and match events.
-   Half-time and full-time transitions.
-   Match statistics and performance analysis.
-   In-match tactical adjustments.
-   Match-speed controls.

The target real-world match duration is approximately **10--12
minutes**, including both halves, half-time, and transitions. This is a
design target and may be adjusted during testing.

## Player and Club Development

The wider management experience is intended to give results meaning
beyond a single match.

Players can develop through training and experience. Relevant systems
include technical and physical attributes, tactical familiarity,
fitness, fatigue, morale, confidence, composure, personality, and team
chemistry.

The longer-term game may also include:

-   Squad and player management.
-   Training programmes and player development.
-   Transfers, scouting, and contracts.
-   Club finances and reputation.
-   Board expectations and club objectives.
-   Leagues, cups, and other competitions.
-   Multiple clubs and rival AI-managed teams.
-   Multi-season career progression.

These systems should support the central management experience rather
than distract from it.

## Core Gameplay Loop

1.  Manage the club and review the squad.
2.  Select the team and substitutes.
3.  Set the formation, roles, and tactics.
4.  Prepare the team for the next match.
5.  Watch the autonomous match unfold.
6.  Make strategic adjustments when necessary.
7.  Review the result, statistics, and player performances.
8.  Develop the squad and prepare for the next fixture.

## Development Priorities

The most important technical and design priority is to make the football
match itself convincing.

The first playable version should focus on proving that autonomous
players can produce understandable and believable football before the
project expands into a complete club-management simulation.

### MVP: Essential Features

-   A 2D football pitch.
-   Two teams with eleven players each.
-   Player movement and basic animations.
-   Ball movement, possession, and basic physics.
-   Goalkeepers, goals, and match timing.
-   Individual player perception and decision-making.
-   Passing, shooting, dribbling, tackling, and defending.
-   Off-ball movement and basic team coordination.
-   Formation-based positioning and basic tactical instructions.
-   Starting lineup and substitute selection.
-   In-match tactical adjustments.
-   Scoreboard, half-time, full-time, and basic match statistics.
-   Match-speed controls.

### MVP Success Criteria

The MVP is successful when:

-   A complete match can run without direct player control.
-   Footballers make meaningful decisions based on their surroundings.
-   Players pass, shoot, defend, and move into useful spaces.
-   Teams maintain recognisable formations and basic structure.
-   Tactical instructions produce visible changes in team behaviour.
-   Player attributes influence decisions or the quality of execution.
-   Team coordination is observable.
-   The manager can influence the match through decisions rather than
    direct movement controls.

### After the MVP

Once the match engine and autonomous football are working reliably,
development can expand into deeper player development, psychology, squad
management, transfers, club management, competitions, and career
progression.

## Technical Design Principles

-   **Simulation first:** Prioritise the match engine and football AI
    before building large management menus.
-   **Modular architecture:** Keep systems such as player AI, team
    tactics, ball physics, match management, player data, and UI
    separated and maintainable.
-   **Efficient runtime AI:** Use deterministic game logic and
    controlled randomness. Do not depend on external large language
    models to make real-time match decisions.
-   **Emergent behaviour:** Prefer reusable decision rules and
    interactions that produce varied situations over heavily scripted
    match sequences.
-   **Readable behaviour:** Players' actions should make sense to the
    user, and tactical differences should be visible.
-   **Incremental development:** Build and test the match in small
    stages, adding complexity only when the previous systems work.
-   **Performance:** Keep decision-making and simulation efficient
    enough to support all 22 players at once.
-   **Scope discipline:** Prove the core match experience before
    expanding into secondary management systems.

## What This Game Is Not

-   It is not a game in which the user manually controls footballers
    during matches.
-   It is not simply an arcade football game with management menus
    attached.
-   It is not a collection of 22 players moving independently without
    team structure.
-   It is not intended to rely on external AI language models for
    real-time football decisions.
-   It is not necessary to reproduce licensed clubs, players, or
    competitions.

## Product Identity

The defining feature of this project is the relationship between
managerial decisions and autonomous football.

The manager creates the conditions: the squad, formation, roles,
tactics, preparation, and strategic changes. The players interpret those
conditions and bring the match to life through their own decisions and
abilities.

**The goal is to build a football management simulation where the user
does not play the match---the user manages the people who do.**
