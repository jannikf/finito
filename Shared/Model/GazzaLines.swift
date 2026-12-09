import Foundation

/// Everything Gazza can say, by scene. Each scene holds plenty of lines and `GazzaMemory`
/// deals them like a deck, so a line comes back only once every other line of its scene has
/// been heard. He speaks as often as before; he just rarely says the same thing twice.
///
/// Every line has to fit two lines on the stage above him (GazzaSpeechFitTests): keep them
/// to about 30 characters, ideally with a full stop, ! or ? or comma near the middle, where
/// the line can break. He never reads or quotes a task's title.
enum GazzaLines {

    // MARK: Resting: nothing has just happened

    /// Nothing planned yet, in the morning.
    static let emptyMorning = [
        String(localized: "Buongiorno! Nothing planned? Bold."), String(localized: "Well? I cleared my schedule."),
        String(localized: "The stage is set. Where is the show?"), String(localized: "Morning! What's the plan?"),
        String(localized: "A blank page. Intriguing."), String(localized: "Espresso first, then tasks?"), String(localized: "Good morning, caro. Well?"),
        String(localized: "The rooster sang. Your turn."), String(localized: "No tasks yet? I'm waiting."), String(localized: "Rise and shine! And plan."),
        String(localized: "Morning rehearsal is empty."), String(localized: "Buongiorno. The stage is bare."),
        String(localized: "Nothing yet? The day is young."), String(localized: "A fresh day. Write something.")
    ]

    /// Nothing planned yet, in the afternoon.
    static let emptyAfternoon = [
        String(localized: "Well? I cleared my schedule."), String(localized: "An empty stage. How avant-garde."), String(localized: "I'm warmed up. Are you?"),
        String(localized: "Siesta, or a plan?"), String(localized: "Nothing? Not even one task?"), String(localized: "The afternoon is wide open."),
        String(localized: "Still a blank programme, eh?"), String(localized: "I'm rehearsing for nothing."), String(localized: "A matinee with no show?"),
        String(localized: "So quiet. Suspiciously quiet."), String(localized: "Shall I just sing, then?"), String(localized: "Plan something. Anything."),
        String(localized: "An empty list. Very chic.")
    ]

    /// Nothing planned, in the evening.
    static let emptyEvening = [
        String(localized: "A quiet evening? Perfetto."), String(localized: "Nothing tonight? Che pace."), String(localized: "The house lights are low, caro."),
        String(localized: "A free evening. Lovely."), String(localized: "No show tonight. Riposo."), String(localized: "Feet up, caro. You've earned it."),
        String(localized: "Wine and nothing. Perfetto."), String(localized: "The theatre rests tonight."), String(localized: "Plan tomorrow? Or not."),
        String(localized: "A night off. How civilised."), String(localized: "Quiet evenings suit you."), String(localized: "Even divas need evenings off.")
    ]

    /// Nothing planned, late at night.
    static let emptyLateNight = [
        String(localized: "Go to bed, caro. I insist."), String(localized: "Even divas sleep, darling."), String(localized: "Shh. The theatre sleeps."),
        String(localized: "Bed, tesoro. Now."), String(localized: "It's late. Even for me."), String(localized: "The moon says goodnight."),
        String(localized: "Close the notebook, caro."), String(localized: "Buonanotte, darling."), String(localized: "Lights out. I mean it."),
        String(localized: "The owls have the stage now."), String(localized: "Tomorrow needs you rested.")
    ]

    /// The list was finished and someone reaches for more: the curtain is down, the bow is
    /// taken, and here comes another task.
    static let moreAfterTheBow = [
        String(localized: "More… what are you doing?"), String(localized: "More?! The curtain is DOWN."), String(localized: "Wait. You want MORE?"),
        String(localized: "I was taking off my makeup!"), String(localized: "After my bow? Che cosa?!"), String(localized: "The roses aren't even swept up."),
        String(localized: "You're not finished? I was."), String(localized: "The curtain fell, caro!"), String(localized: "I've hung up my cape!"),
        String(localized: "More? After that finale?"), String(localized: "Che? The show is over!"), String(localized: "The audience went home!"),
        String(localized: "I'm already in my slippers."), String(localized: "My bow was perfect. Now this?"), String(localized: "Encore? You're relentless."),
        String(localized: "The stage is swept, darling!")
    ]

    /// Everything done, nothing open.
    static let allDone = [
        String(localized: "Magnifico. I'll take the credit."), String(localized: "Finito! The house lights are up."),
        String(localized: "Take a bow. I already did."), String(localized: "Bravissimo. Roses by the door."), String(localized: "Finito! Rest those hands."),
        String(localized: "All done. I'm so proud."), String(localized: "The day is complete. Bravo."), String(localized: "Nothing left. Bellissimo."),
        String(localized: "Bask in it, caro. Bask."), String(localized: "Done! Now, a little gelato?"), String(localized: "What a day. Molto bene."),
        String(localized: "The roses are all yours."), String(localized: "Empty list, full heart."), String(localized: "The critics adore you."),
        String(localized: "Curtain down. Feet up.")
    ]

    /// One task, nothing done yet.
    static let solo = [
        String(localized: "A solo! Very avant-garde."), String(localized: "Just one? Bellissimo."), String(localized: "One task. A monologue, si?"),
        String(localized: "One task. Pure focus."), String(localized: "A solo performance. Bravo."), String(localized: "Just the one? Elegante."),
        String(localized: "A single aria. Lovely."), String(localized: "One and only. Magnifico."), String(localized: "Simple. I adore simple."),
        String(localized: "One task, all the spotlight."), String(localized: "A one-act wonder, caro.")
    ]

    /// One task, added after the list was finished.
    static let soloEncore = [
        String(localized: "Fine. One encore. ONE."), String(localized: "An encore, for the fans."), String(localized: "Back on stage? For you, si."),
        String(localized: "One more bow. Then I leave."), String(localized: "One encore. Short and sweet."), String(localized: "Just one more? For you."),
        String(localized: "A brief encore, si."), String(localized: "One more bow. Quickly."), String(localized: "A tiny encore. Va bene."),
        String(localized: "The fans get one more.")
    ]

    /// One task left, with others done.
    static let lastOne = [
        String(localized: "The finale approaches!"), String(localized: "One more. Make it dramatic."), String(localized: "The last act, darling."),
        String(localized: "Almost there, tesoro!"), String(localized: "One to go! Andiamo!"), String(localized: "The last aria awaits."),
        String(localized: "Just one left. Breathe."), String(localized: "The final scene, caro."), String(localized: "So close to the roses!"),
        String(localized: "Last one. Make it shine.")
    ]

    /// A few tasks, added after the list was finished.
    static let encoreShow = [
        String(localized: "This encore has encores."), String(localized: "So much for my curtain call."), String(localized: "The fans won't let me leave."),
        String(localized: "A second show? Nobody told me."), String(localized: "Encore after encore, caro."), String(localized: "I thought we were done."),
        String(localized: "Round two, apparently."), String(localized: "The show must go on. Again."), String(localized: "My curtain call, cancelled."),
        String(localized: "Back to work. Che fatica.")
    ]

    /// A handful of tasks open.
    static let steady = [
        String(localized: "One at a time, darling."), String(localized: "Andiamo! Piano, piano."), String(localized: "Allora… which one first?"),
        String(localized: "A nice little programme."), String(localized: "Step by step, caro."), String(localized: "First things first, si?"),
        String(localized: "Pick one. I'll applaud."), String(localized: "A tidy show today."), String(localized: "Easy does it. Bene."),
        String(localized: "Piano. One, then the next."), String(localized: "Just the next one, tesoro."), String(localized: "A good day's work ahead."),
        String(localized: "Small acts, big show.")
    ]

    /// Six to nine tasks open.
    static let bigShow = [
        String(localized: "Piano, piano. Breathe."), String(localized: "A big show today, eh?"), String(localized: "Mamma mia, what a programme."),
        String(localized: "A full house today!"), String(localized: "Lots to do. Deep breaths."), String(localized: "One at a time. Always."),
        String(localized: "A long opera. We pace it."), String(localized: "Big day. Bigger applause."), String(localized: "Start small, finish grand."),
        String(localized: "The programme is ambitious."), String(localized: "Courage, caro. One by one."), String(localized: "Plenty of acts. Andiamo.")
    ]

    /// Ten or more tasks open.
    static let overwhelmed = [
        String(localized: "Ten tasks?! Have mercy!"), String(localized: "Mamma mia, the programme!"), String(localized: "Fetch my fainting couch."),
        String(localized: "Too many! I'm swooning."), String(localized: "Aiuto! So many acts!"), String(localized: "I need a lie-down. Now."),
        String(localized: "The list! It goes on!"), String(localized: "Mamma mia. Ten or more?!"), String(localized: "Cut something? Please?"),
        String(localized: "I'm drowning in drama."), String(localized: "Hold me, caro. So many."), String(localized: "A festival, not a day!")
    ]

    // MARK: Reactions: something just happened

    static let firstTask = [
        String(localized: "Ecco! The curtain rises."), String(localized: "Andiamo! Act one."), String(localized: "Finalmente, a plot!"),
        String(localized: "Places, everyone! Presto!"), String(localized: "Ah, the overture. Bellissimo."), String(localized: "Lights! Music! A task!"),
        String(localized: "The orchestra tunes up."), String(localized: "Act one, scene one. Bravo."), String(localized: "A story begins. I'm in it."),
        String(localized: "Silenzio! The show starts."), String(localized: "The first note. Molto bene."), String(localized: "And so it begins, caro."),
        String(localized: "Overture! I'm ready."), String(localized: "Let the drama commence!"), String(localized: "A premiere! Fetch my scarf."),
        String(localized: "The stage is no longer bare."), String(localized: "One task. A star is born."), String(localized: "Opening night, tesoro!"),
        String(localized: "Maestro, if you please."), String(localized: "The libretto has a page one."), String(localized: "The curtain twitches…"),
        String(localized: "Bene. Now we have a show."), String(localized: "Cue the violins!"), String(localized: "Ah! Something to do. Finally.")
    ]

    static let encore = [
        String(localized: "Mamma mia, an encore?!"), String(localized: "But I already took my bow!"), String(localized: "Again? Fine. For the fans."),
        String(localized: "The curtain was DOWN, darling."), String(localized: "Che sorpresa! A second act."), String(localized: "I had my coat on!"),
        String(localized: "More? What are you doing?!"), String(localized: "Bis! Bis! Oh, it's you."), String(localized: "My feet are in the bath!"),
        String(localized: "The stagehands went home!"), String(localized: "Fine. Fine! One more aria."), String(localized: "I'd ordered the risotto…"),
        String(localized: "The flowers are wilting, caro."), String(localized: "An encore nobody asked for."), String(localized: "Back into the costume. Ugh."),
        String(localized: "You call this a curtain call?"), String(localized: "Dai! I'd just sat down."), String(localized: "Che fatica. Lights up again."),
        String(localized: "I'd already read the reviews!"), String(localized: "Encore? My throat, darling!"), String(localized: "Someone wake the orchestra."),
        String(localized: "Ah, the fans demand more.")
    ]

    static let encoreGrows = [
        String(localized: "Another? This encore has encores."), String(localized: "I'm calling my agent."), String(localized: "The fans are insatiable."),
        String(localized: "Still more? Bravo… I suppose."), String(localized: "The curtain is a suggestion now?"), String(localized: "This finale won't end."),
        String(localized: "Act four? There is no act four."), String(localized: "My understudy should do this."), String(localized: "Is this Wagner now? Long."),
        String(localized: "Encore number… I lost count."), String(localized: "The ushers are crying."), String(localized: "Even Verdi stopped eventually."),
        String(localized: "We'll be here till dawn."), String(localized: "Another bis? Che coraggio."), String(localized: "The audience left, caro."),
        String(localized: "My bow is getting sloppy."), String(localized: "I'm on my third costume."), String(localized: "Basta… no? Fine. Va bene.")
    ]

    static let added = [
        String(localized: "Another one? Ma dai…"), String(localized: "Si, si. Add it to my tab."), String(localized: "The programme grows. Again."),
        String(localized: "More? I'm an artist, not a mule."), String(localized: "Bene. I'll pencil it in."), String(localized: "Another role? I'm versatile."),
        String(localized: "Noted. With a sigh."), String(localized: "Si, si. Very important."), String(localized: "The plot thickens. Again."),
        String(localized: "I'll pretend to be surprised."), String(localized: "Write it in the libretto."), String(localized: "Another aria to learn. Ecco."),
        String(localized: "Fine. Squeeze it in."), String(localized: "More shiny things for me?"), String(localized: "Allora… and this one too?"),
        String(localized: "Of course. Why not. Bene."), String(localized: "The cast grows, caro."), String(localized: "Ma certo. Another one."),
        String(localized: "A new scene. How novel."), String(localized: "Hmm. I sense a subplot."), String(localized: "On the list. Molto bene."),
        String(localized: "Another? You're ambitious."), String(localized: "I'll fetch more pencils.")
    ]

    static let piling = [
        String(localized: "Basta! My schedule weeps."), String(localized: "This opera is getting long."), String(localized: "Mamma mia, the paperwork!"),
        String(localized: "Someone fetch my fan."), String(localized: "So many roles, so little me."), String(localized: "The libretto is a novel now."),
        String(localized: "Che cosa? Another one?"), String(localized: "My quill is getting tired."), String(localized: "This is a three-act opera."),
        String(localized: "We need a bigger stage."), String(localized: "Even Puccini would edit this."), String(localized: "Interval, anyone? No? Fine."),
        String(localized: "The cast list is scrolling."), String(localized: "Ma dai, have some mercy."), String(localized: "The orchestra wants overtime."),
        String(localized: "So much drama. Too much."), String(localized: "Someone hire an assistant."), String(localized: "My nest isn't this crowded.")
    ]

    static let crowded = [
        String(localized: "Ten?! Madonna mia, mercy!"), String(localized: "Fetch my fainting couch!"), String(localized: "My agent will hear of this!"),
        String(localized: "An opera in far too many acts."), String(localized: "Che disastro! I need a nap."), String(localized: "Ten! Call an ambulance!"),
        String(localized: "I feel faint. Truly faint."), String(localized: "Not an opera. A saga!"), String(localized: "Ten acts? Not even Wagner!"),
        String(localized: "I can't breathe! So many!"), String(localized: "Somebody open a window!"), String(localized: "Aiuto! The programme is huge!"),
        String(localized: "Smelling salts, presto!"), String(localized: "My feathers are falling out."), String(localized: "We need an interval. Now."),
        String(localized: "Dramatic swoon incoming…"), String(localized: "This is a cry for help."), String(localized: "Madonna! Count them! TEN!")
    ]

    static let lateShift = [
        String(localized: "At this hour? Mamma mia."), String(localized: "The theatre is closed, caro!"), String(localized: "Midnight rehearsals? Tragico."),
        String(localized: "A task? At this hour?!"), String(localized: "Even the moon is yawning."), String(localized: "Midnight? My beauty sleep!"),
        String(localized: "The phantom says go to bed."), String(localized: "Night shift? I want overtime."), String(localized: "Sleep is also a task, caro."),
        String(localized: "Shh! The neighbours, tesoro."), String(localized: "Write it down. Do it tomorrow."), String(localized: "The owls are judging you."),
        String(localized: "My curlers are already in!"), String(localized: "Tomorrow is also a day, caro."), String(localized: "I'm in my pyjamas, darling.")
    ]

    static let firstWin = [
        String(localized: "Uno! The applause begins."), String(localized: "Bravo! A modest triumph."), String(localized: "The first bow. Molto elegante."),
        String(localized: "One down! Bravo, bravo."), String(localized: "The first applause. Lovely."), String(localized: "Ecco! A start. A good one."),
        String(localized: "Uno! The crowd stirs."), String(localized: "A promising debut, caro."), String(localized: "First note: perfetto."),
        String(localized: "The critics lean forward."), String(localized: "One! I felt that in my soul."), String(localized: "Off the mark! Andiamo!"),
        String(localized: "A fine opening number."), String(localized: "That's how a star begins."), String(localized: "The first rose lands. Si!"),
        String(localized: "Bene! The warm-up is over."), String(localized: "I knew you had it in you."), String(localized: "Small, but magnificent.")
    ]

    static let completed = [
        String(localized: "Bene! I'll allow it."), String(localized: "Another bow. Effortless."), String(localized: "Bravissimo. Mostly my doing."),
        String(localized: "Perfetto. Next!"), String(localized: "Ciao, little task!"), String(localized: "Arrivederci, task!"), String(localized: "Done! Next scene, please."),
        String(localized: "Smooth. Like my vibrato."), String(localized: "Another one gone. Ciao!"), String(localized: "Molto bene, tesoro."),
        String(localized: "That one never stood a chance."), String(localized: "Elegante. Truly elegante."), String(localized: "Tick! Music to my ears."),
        String(localized: "Brava! Bravo! Bravissimo."), String(localized: "Gone, like a high C."), String(localized: "Si! That's how it's done."),
        String(localized: "A neat little aria."), String(localized: "Applause, applause. Grazie."), String(localized: "Done and dusted. Bellissimo."),
        String(localized: "I'll add it to my memoirs."), String(localized: "Che bello. Another bow."), String(localized: "Off it goes, into history."),
        String(localized: "Nicely sung, caro."), String(localized: "Encore? No. Next!"), String(localized: "Polished like a silver spoon.")
    ]

    static let momentum = [
        String(localized: "Presto, presto! Look at us!"), String(localized: "Now THIS is tempo!"), String(localized: "A crescendo! Don't stop!"),
        String(localized: "Fantastico! Keep going!"), String(localized: "The crowd goes wild!"), String(localized: "Allegro! Allegro!"),
        String(localized: "We're on fire! Not literally."), String(localized: "Fortissimo! Look at you go!"), String(localized: "Tempo, tempo! Bellissimo!"),
        String(localized: "A sprint? I love it."), String(localized: "Bravo! Bravo! Bravo!"), String(localized: "Faster than Figaro!"),
        String(localized: "My feathers are fluttering!"), String(localized: "The orchestra can't keep up!"), String(localized: "Presto! Don't let it cool!"),
        String(localized: "What a run! Mamma mia!"), String(localized: "Tick, tick, tick! Magnifico!"), String(localized: "Unstoppable! Like my ego."),
        String(localized: "The crowd is on its feet!")
    ]

    static let finale = [
        String(localized: "One left! The grand finale!"), String(localized: "Ecco, the last act!"), String(localized: "Save your best for the bow!"),
        String(localized: "I can hear the applause…"), String(localized: "Just one more! Avanti!"), String(localized: "The final aria, tesoro."),
        String(localized: "One left. The drumroll…"), String(localized: "Last one! Make it sing."), String(localized: "So close! I'm tearing up."),
        String(localized: "The curtain is trembling…"), String(localized: "Ultimo! The big finish!"), String(localized: "One more and I bow."),
        String(localized: "The high note is near!"), String(localized: "Finish it. Then roses."), String(localized: "Hold the applause… almost."),
        String(localized: "Final scene. Places!"), String(localized: "One task between us and glory."), String(localized: "The finale! Molto drama!")
    ]

    static let cleared = [
        String(localized: "FINITO! Bravissimo!"), String(localized: "Magnifico! I'll take the credit."), String(localized: "Throw the roses! Throw them!"),
        String(localized: "A standing ovation, per favore."), String(localized: "The critics weep with joy!"), String(localized: "Bravissimo! Brava! Bravo!"),
        String(localized: "FINITO! Somebody cry for me."), String(localized: "Curtain! Roses! Champagne!"), String(localized: "La commedia è finita!"),
        String(localized: "Done! I'm framing this day."), String(localized: "Magnifico! What a show!"), String(localized: "All done! I'll sign autographs."),
        String(localized: "Che spettacolo! FINITO!"), String(localized: "The day is a masterpiece."), String(localized: "Finito! I need a moment."),
        String(localized: "Bow with me, caro. Lower."), String(localized: "The list is empty! Gloria!"), String(localized: "Every task. Every one. Bravo!")
    ]

    static let grandFinale = [
        String(localized: "A whole opera! I need a lie-down."), String(localized: "Stupendo! A legendary run!"), String(localized: "Verdi himself would weep."),
        String(localized: "Eight acts! An epic!"), String(localized: "Legendary. They'll write songs."), String(localized: "A marathon! I need a bath."),
        String(localized: "Bravissimo! A full season!"), String(localized: "This goes in the history books."), String(localized: "Even La Scala is impressed."),
        String(localized: "I'm exhausted, and I watched!"), String(localized: "Magnum opus! Truly!"), String(localized: "Roses everywhere! Everywhere!"),
        String(localized: "The critics have fainted."), String(localized: "What a run. What a day."), String(localized: "A theatre in your name, caro."),
        String(localized: "Immortale! An epic day!")
    ]

    static let undone = [
        String(localized: "Che cosa?! I'd taken my bow!"), String(localized: "An unrequested encore."), String(localized: "Back from the dead? Dramatic."),
        String(localized: "The curtain rises… again?"), String(localized: "Wait, it's back? Ghost task!"), String(localized: "Resurrection! How operatic."),
        String(localized: "Unfinished? The plot twists!"), String(localized: "I already bowed for that one!"), String(localized: "Rewind! Da capo!"),
        String(localized: "A second chance. How noble."), String(localized: "It returns, like a sequel."), String(localized: "Back on the stage, little one."),
        String(localized: "I'll un-applaud, then."), String(localized: "My roses! Give them back."), String(localized: "Not finished? Scandaloso!"),
        String(localized: "Mistakes happen. Rarely, to me.")
    ]

    static let reordered = [
        String(localized: "A new leading role!"), String(localized: "Recasting! How scandalous."), String(localized: "As director, I approve."),
        String(localized: "Shuffle the cast, si."), String(localized: "A new running order!"), String(localized: "The understudy gets a chance."),
        String(localized: "Bold casting. I like it."), String(localized: "Star billing for that one!"), String(localized: "Move over, prima donna."),
        String(localized: "Shuffled! Very avant-garde."), String(localized: "Rewriting the programme, eh?"), String(localized: "Top of the bill? Fancy."),
        String(localized: "Musical chairs! Bravo."), String(localized: "The director has spoken."), String(localized: "Fresh choreography!"),
        String(localized: "Who's up first now? Ooh."), String(localized: "A plot twist in the line-up!"), String(localized: "Promoted! Overnight star."),
        String(localized: "That one was waiting backstage."), String(localized: "I'd have done the same. Si.")
    ]

    static let removed = [
        String(localized: "Cut! We never speak of it."), String(localized: "Arrivederci. Nobody liked you."), String(localized: "A tighter show. Bellissimo."),
        String(localized: "Into the bin, con amore."), String(localized: "Cut from the show. Brutal."), String(localized: "Gone! No curtain call for you."),
        String(localized: "Edited out. Like my rivals."), String(localized: "A bold cut. Very modern."), String(localized: "The cutting-room floor, caro."),
        String(localized: "It wasn't ready for the stage."), String(localized: "Snip! Molto efficiente."), String(localized: "Fired! No reference."),
        String(localized: "The bin is hungry tonight."), String(localized: "Off you go, understudy."), String(localized: "Less is more, darling."),
        String(localized: "Pfft. No stage presence."), String(localized: "Rest in peace, little task.")
    ]

    static let cutToCurtain = [
        String(localized: "Cut! And that's a wrap."), String(localized: "Finito… by editing. Clever."), String(localized: "A short show is still a show."),
        String(localized: "Cut the last scene! Finito!"), String(localized: "Shortened! Still a triumph."), String(localized: "Done, in a manner of speaking."),
        String(localized: "The director's cut. Finito."), String(localized: "That's one way to finish."), String(localized: "A crafty ending. I approve."),
        String(localized: "Curtain! A little early. Si."), String(localized: "Snip, and finito. Elegante."), String(localized: "No finale? Still applause."),
        String(localized: "Finished by the red pen!")
    ]

    static let cancelledShow = [
        String(localized: "We cancel the whole show?!"), String(localized: "No show? Tragico… and restful."), String(localized: "Cancelled! The scandal!"),
        String(localized: "The whole show? Cancellato!"), String(localized: "Refund the tickets, I guess."), String(localized: "A day off? Bellissimo."),
        String(localized: "I'll go home, then. Ciao."), String(localized: "Empty stage. Very zen."), String(localized: "The premiere is postponed."),
        String(localized: "My costume, wasted. Wasted!"), String(localized: "Cancelled? My public!"), String(localized: "Ah, the art of doing nothing.")
    ]

    static let edited = [
        String(localized: "A rewrite! Very professional."), String(localized: "Le mot giusto, finalmente."), String(localized: "Better diction. Bravo."),
        String(localized: "The libretto improves."), String(localized: "A rewrite! Very Puccini."), String(localized: "Revisions! How literary."),
        String(localized: "Better. Much better. Bravo."), String(localized: "Fixing the script? Smart."), String(localized: "The words sing now."),
        String(localized: "Edited! Like a true auteur."), String(localized: "That's clearer. Grazie."), String(localized: "Ah, the second draft."),
        String(localized: "Polishing the lines, si?"), String(localized: "Nice phrasing, caro."), String(localized: "The librettist is busy!"),
        String(localized: "Rewrites before opening night."), String(localized: "Every word counts. Bene.")
    ]
}
