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
        "Buongiorno! Nothing planned? Bold.", "Well? I cleared my schedule.",
        "The stage is set. Where is the show?", "Morning! What's the plan?",
        "A blank page. Intriguing.", "Espresso first, then tasks?", "Good morning, caro. Well?",
        "The rooster sang. Your turn.", "No tasks yet? I'm waiting.", "Rise and shine! And plan.",
        "Morning rehearsal is empty.", "Buongiorno. The stage is bare.",
        "Nothing yet? The day is young.", "A fresh day. Write something."
    ]

    /// Nothing planned yet, in the afternoon.
    static let emptyAfternoon = [
        "Well? I cleared my schedule.", "An empty stage. How avant-garde.", "I'm warmed up. Are you?",
        "Siesta, or a plan?", "Nothing? Not even one task?", "The afternoon is wide open.",
        "Still a blank programme, eh?", "I'm rehearsing for nothing.", "A matinee with no show?",
        "So quiet. Suspiciously quiet.", "Shall I just sing, then?", "Plan something. Anything.",
        "An empty list. Very chic."
    ]

    /// Nothing planned, in the evening.
    static let emptyEvening = [
        "A quiet evening? Perfetto.", "Nothing tonight? Che pace.", "The house lights are low, caro.",
        "A free evening. Lovely.", "No show tonight. Riposo.", "Feet up, caro. You've earned it.",
        "Wine and nothing. Perfetto.", "The theatre rests tonight.", "Plan tomorrow? Or not.",
        "A night off. How civilised.", "Quiet evenings suit you.", "Even divas need evenings off."
    ]

    /// Nothing planned, late at night.
    static let emptyLateNight = [
        "Go to bed, caro. I insist.", "Even divas sleep, darling.", "Shh. The theatre sleeps.",
        "Bed, tesoro. Now.", "It's late. Even for me.", "The moon says goodnight.",
        "Close the notebook, caro.", "Buonanotte, darling.", "Lights out. I mean it.",
        "The owls have the stage now.", "Tomorrow needs you rested."
    ]

    /// The list was finished and someone reaches for more: the curtain is down, the bow is
    /// taken, and here comes another task.
    static let moreAfterTheBow = [
        "More… what are you doing?", "More?! The curtain is DOWN.", "Wait. You want MORE?",
        "I was taking off my makeup!", "After my bow? Che cosa?!", "The roses aren't even swept up.",
        "You're not finished? I was.", "The curtain fell, caro!", "I've hung up my cape!",
        "More? After that finale?", "Che? The show is over!", "The audience went home!",
        "I'm already in my slippers.", "My bow was perfect. Now this?", "Encore? You're relentless.",
        "The stage is swept, darling!"
    ]

    /// Everything done, nothing open.
    static let allDone = [
        "Magnifico. I'll take the credit.", "Finito! The house lights are up.",
        "Take a bow. I already did.", "Bravissimo. Roses by the door.", "Finito! Rest those hands.",
        "All done. I'm so proud.", "The day is complete. Bravo.", "Nothing left. Bellissimo.",
        "Bask in it, caro. Bask.", "Done! Now, a little gelato?", "What a day. Molto bene.",
        "The roses are all yours.", "Empty list, full heart.", "The critics adore you.",
        "Curtain down. Feet up."
    ]

    /// One task, nothing done yet.
    static let solo = [
        "A solo! Very avant-garde.", "Just one? Bellissimo.", "One task. A monologue, si?",
        "One task. Pure focus.", "A solo performance. Bravo.", "Just the one? Elegante.",
        "A single aria. Lovely.", "One and only. Magnifico.", "Simple. I adore simple.",
        "One task, all the spotlight.", "A one-act wonder, caro."
    ]

    /// One task, added after the list was finished.
    static let soloEncore = [
        "Fine. One encore. ONE.", "An encore, for the fans.", "Back on stage? For you, si.",
        "One more bow. Then I leave.", "One encore. Short and sweet.", "Just one more? For you.",
        "A brief encore, si.", "One more bow. Quickly.", "A tiny encore. Va bene.",
        "The fans get one more."
    ]

    /// One task left, with others done.
    static let lastOne = [
        "The finale approaches!", "One more. Make it dramatic.", "The last act, darling.",
        "Almost there, tesoro!", "One to go! Andiamo!", "The last aria awaits.",
        "Just one left. Breathe.", "The final scene, caro.", "So close to the roses!",
        "Last one. Make it shine."
    ]

    /// A few tasks, added after the list was finished.
    static let encoreShow = [
        "This encore has encores.", "So much for my curtain call.", "The fans won't let me leave.",
        "A second show? Nobody told me.", "Encore after encore, caro.", "I thought we were done.",
        "Round two, apparently.", "The show must go on. Again.", "My curtain call, cancelled.",
        "Back to work. Che fatica."
    ]

    /// A handful of tasks open.
    static let steady = [
        "One at a time, darling.", "Andiamo! Piano, piano.", "Allora… which one first?",
        "A nice little programme.", "Step by step, caro.", "First things first, si?",
        "Pick one. I'll applaud.", "A tidy show today.", "Easy does it. Bene.",
        "Piano. One, then the next.", "Just the next one, tesoro.", "A good day's work ahead.",
        "Small acts, big show."
    ]

    /// Six to nine tasks open.
    static let bigShow = [
        "Piano, piano. Breathe.", "A big show today, eh?", "Mamma mia, what a programme.",
        "A full house today!", "Lots to do. Deep breaths.", "One at a time. Always.",
        "A long opera. We pace it.", "Big day. Bigger applause.", "Start small, finish grand.",
        "The programme is ambitious.", "Courage, caro. One by one.", "Plenty of acts. Andiamo."
    ]

    /// Ten or more tasks open.
    static let overwhelmed = [
        "Ten tasks?! Have mercy!", "Mamma mia, the programme!", "Fetch my fainting couch.",
        "Too many! I'm swooning.", "Aiuto! So many acts!", "I need a lie-down. Now.",
        "The list! It goes on!", "Mamma mia. Ten or more?!", "Cut something? Please?",
        "I'm drowning in drama.", "Hold me, caro. So many.", "A festival, not a day!"
    ]

    // MARK: Reactions: something just happened

    static let firstTask = [
        "Ecco! The curtain rises.", "Andiamo! Act one.", "Finalmente, a plot!",
        "Places, everyone! Presto!", "Ah, the overture. Bellissimo.", "Lights! Music! A task!",
        "The orchestra tunes up.", "Act one, scene one. Bravo.", "A story begins. I'm in it.",
        "Silenzio! The show starts.", "The first note. Molto bene.", "And so it begins, caro.",
        "Overture! I'm ready.", "Let the drama commence!", "A premiere! Fetch my scarf.",
        "The stage is no longer bare.", "One task. A star is born.", "Opening night, tesoro!",
        "Maestro, if you please.", "The libretto has a page one.", "The curtain twitches…",
        "Bene. Now we have a show.", "Cue the violins!", "Ah! Something to do. Finally."
    ]

    static let encore = [
        "Mamma mia, an encore?!", "But I already took my bow!", "Again? Fine. For the fans.",
        "The curtain was DOWN, darling.", "Che sorpresa! A second act.", "I had my coat on!",
        "More? What are you doing?!", "Bis! Bis! Oh, it's you.", "My feet are in the bath!",
        "The stagehands went home!", "Fine. Fine! One more aria.", "I'd ordered the risotto…",
        "The flowers are wilting, caro.", "An encore nobody asked for.", "Back into the costume. Ugh.",
        "You call this a curtain call?", "Dai! I'd just sat down.", "Che fatica. Lights up again.",
        "I'd already read the reviews!", "Encore? My throat, darling!", "Someone wake the orchestra.",
        "Ah, the fans demand more."
    ]

    static let encoreGrows = [
        "Another? This encore has encores.", "I'm calling my agent.", "The fans are insatiable.",
        "Still more? Bravo… I suppose.", "The curtain is a suggestion now?", "This finale won't end.",
        "Act four? There is no act four.", "My understudy should do this.", "Is this Wagner now? Long.",
        "Encore number… I lost count.", "The ushers are crying.", "Even Verdi stopped eventually.",
        "We'll be here till dawn.", "Another bis? Che coraggio.", "The audience left, caro.",
        "My bow is getting sloppy.", "I'm on my third costume.", "Basta… no? Fine. Va bene."
    ]

    static let added = [
        "Another one? Ma dai…", "Si, si. Add it to my tab.", "The programme grows. Again.",
        "More? I'm an artist, not a mule.", "Bene. I'll pencil it in.", "Another role? I'm versatile.",
        "Noted. With a sigh.", "Si, si. Very important.", "The plot thickens. Again.",
        "I'll pretend to be surprised.", "Write it in the libretto.", "Another aria to learn. Ecco.",
        "Fine. Squeeze it in.", "More shiny things for me?", "Allora… and this one too?",
        "Of course. Why not. Bene.", "The cast grows, caro.", "Ma certo. Another one.",
        "A new scene. How novel.", "Hmm. I sense a subplot.", "On the list. Molto bene.",
        "Another? You're ambitious.", "I'll fetch more pencils."
    ]

    static let piling = [
        "Basta! My schedule weeps.", "This opera is getting long.", "Mamma mia, the paperwork!",
        "Someone fetch my fan.", "So many roles, so little me.", "The libretto is a novel now.",
        "Che cosa? Another one?", "My quill is getting tired.", "This is a three-act opera.",
        "We need a bigger stage.", "Even Puccini would edit this.", "Interval, anyone? No? Fine.",
        "The cast list is scrolling.", "Ma dai, have some mercy.", "The orchestra wants overtime.",
        "So much drama. Too much.", "Someone hire an assistant.", "My nest isn't this crowded."
    ]

    static let crowded = [
        "Ten?! Madonna mia, mercy!", "Fetch my fainting couch!", "My agent will hear of this!",
        "An opera in far too many acts.", "Che disastro! I need a nap.", "Ten! Call an ambulance!",
        "I feel faint. Truly faint.", "Not an opera. A saga!", "Ten acts? Not even Wagner!",
        "I can't breathe! So many!", "Somebody open a window!", "Aiuto! The programme is huge!",
        "Smelling salts, presto!", "My feathers are falling out.", "We need an interval. Now.",
        "Dramatic swoon incoming…", "This is a cry for help.", "Madonna! Count them! TEN!"
    ]

    static let lateShift = [
        "At this hour? Mamma mia.", "The theatre is closed, caro!", "Midnight rehearsals? Tragico.",
        "A task? At this hour?!", "Even the moon is yawning.", "Midnight? My beauty sleep!",
        "The phantom says go to bed.", "Night shift? I want overtime.", "Sleep is also a task, caro.",
        "Shh! The neighbours, tesoro.", "Write it down. Do it tomorrow.", "The owls are judging you.",
        "My curlers are already in!", "Tomorrow is also a day, caro.", "I'm in my pyjamas, darling."
    ]

    static let firstWin = [
        "Uno! The applause begins.", "Bravo! A modest triumph.", "The first bow. Molto elegante.",
        "One down! Bravo, bravo.", "The first applause. Lovely.", "Ecco! A start. A good one.",
        "Uno! The crowd stirs.", "A promising debut, caro.", "First note: perfetto.",
        "The critics lean forward.", "One! I felt that in my soul.", "Off the mark! Andiamo!",
        "A fine opening number.", "That's how a star begins.", "The first rose lands. Si!",
        "Bene! The warm-up is over.", "I knew you had it in you.", "Small, but magnificent."
    ]

    static let completed = [
        "Bene! I'll allow it.", "Another bow. Effortless.", "Bravissimo. Mostly my doing.",
        "Perfetto. Next!", "Ciao, little task!", "Arrivederci, task!", "Done! Next scene, please.",
        "Smooth. Like my vibrato.", "Another one gone. Ciao!", "Molto bene, tesoro.",
        "That one never stood a chance.", "Elegante. Truly elegante.", "Tick! Music to my ears.",
        "Brava! Bravo! Bravissimo.", "Gone, like a high C.", "Si! That's how it's done.",
        "A neat little aria.", "Applause, applause. Grazie.", "Done and dusted. Bellissimo.",
        "I'll add it to my memoirs.", "Che bello. Another bow.", "Off it goes, into history.",
        "Nicely sung, caro.", "Encore? No. Next!", "Polished like a silver spoon."
    ]

    static let momentum = [
        "Presto, presto! Look at us!", "Now THIS is tempo!", "A crescendo! Don't stop!",
        "Fantastico! Keep going!", "The crowd goes wild!", "Allegro! Allegro!",
        "We're on fire! Not literally.", "Fortissimo! Look at you go!", "Tempo, tempo! Bellissimo!",
        "A sprint? I love it.", "Bravo! Bravo! Bravo!", "Faster than Figaro!",
        "My feathers are fluttering!", "The orchestra can't keep up!", "Presto! Don't let it cool!",
        "What a run! Mamma mia!", "Tick, tick, tick! Magnifico!", "Unstoppable! Like my ego.",
        "The crowd is on its feet!"
    ]

    static let finale = [
        "One left! The grand finale!", "Ecco, the last act!", "Save your best for the bow!",
        "I can hear the applause…", "Just one more! Avanti!", "The final aria, tesoro.",
        "One left. The drumroll…", "Last one! Make it sing.", "So close! I'm tearing up.",
        "The curtain is trembling…", "Ultimo! The big finish!", "One more and I bow.",
        "The high note is near!", "Finish it. Then roses.", "Hold the applause… almost.",
        "Final scene. Places!", "One task between us and glory.", "The finale! Molto drama!"
    ]

    static let cleared = [
        "FINITO! Bravissimo!", "Magnifico! I'll take the credit.", "Throw the roses! Throw them!",
        "A standing ovation, per favore.", "The critics weep with joy!", "Bravissimo! Brava! Bravo!",
        "FINITO! Somebody cry for me.", "Curtain! Roses! Champagne!", "La commedia è finita!",
        "Done! I'm framing this day.", "Magnifico! What a show!", "All done! I'll sign autographs.",
        "Che spettacolo! FINITO!", "The day is a masterpiece.", "Finito! I need a moment.",
        "Bow with me, caro. Lower.", "The list is empty! Gloria!", "Every task. Every one. Bravo!"
    ]

    static let grandFinale = [
        "A whole opera! I need a lie-down.", "Stupendo! A legendary run!", "Verdi himself would weep.",
        "Eight acts! An epic!", "Legendary. They'll write songs.", "A marathon! I need a bath.",
        "Bravissimo! A full season!", "This goes in the history books.", "Even La Scala is impressed.",
        "I'm exhausted, and I watched!", "Magnum opus! Truly!", "Roses everywhere! Everywhere!",
        "The critics have fainted.", "What a run. What a day.", "A theatre in your name, caro.",
        "Immortale! An epic day!"
    ]

    static let undone = [
        "Che cosa?! I'd taken my bow!", "An unrequested encore.", "Back from the dead? Dramatic.",
        "The curtain rises… again?", "Wait, it's back? Ghost task!", "Resurrection! How operatic.",
        "Unfinished? The plot twists!", "I already bowed for that one!", "Rewind! Da capo!",
        "A second chance. How noble.", "It returns, like a sequel.", "Back on the stage, little one.",
        "I'll un-applaud, then.", "My roses! Give them back.", "Not finished? Scandaloso!",
        "Mistakes happen. Rarely, to me."
    ]

    static let reordered = [
        "A new leading role!", "Recasting! How scandalous.", "As director, I approve.",
        "Shuffle the cast, si.", "A new running order!", "The understudy gets a chance.",
        "Bold casting. I like it.", "Star billing for that one!", "Move over, prima donna.",
        "Shuffled! Very avant-garde.", "Rewriting the programme, eh?", "Top of the bill? Fancy.",
        "Musical chairs! Bravo.", "The director has spoken.", "Fresh choreography!",
        "Who's up first now? Ooh.", "A plot twist in the line-up!", "Promoted! Overnight star.",
        "That one was waiting backstage.", "I'd have done the same. Si."
    ]

    static let removed = [
        "Cut! We never speak of it.", "Arrivederci. Nobody liked you.", "A tighter show. Bellissimo.",
        "Into the bin, con amore.", "Cut from the show. Brutal.", "Gone! No curtain call for you.",
        "Edited out. Like my rivals.", "A bold cut. Very modern.", "The cutting-room floor, caro.",
        "It wasn't ready for the stage.", "Snip! Molto efficiente.", "Fired! No reference.",
        "The bin is hungry tonight.", "Off you go, understudy.", "Less is more, darling.",
        "Pfft. No stage presence.", "Rest in peace, little task."
    ]

    static let cutToCurtain = [
        "Cut! And that's a wrap.", "Finito… by editing. Clever.", "A short show is still a show.",
        "Cut the last scene! Finito!", "Shortened! Still a triumph.", "Done, in a manner of speaking.",
        "The director's cut. Finito.", "That's one way to finish.", "A crafty ending. I approve.",
        "Curtain! A little early. Si.", "Snip, and finito. Elegante.", "No finale? Still applause.",
        "Finished by the red pen!"
    ]

    static let cancelledShow = [
        "We cancel the whole show?!", "No show? Tragico… and restful.", "Cancelled! The scandal!",
        "The whole show? Cancellato!", "Refund the tickets, I guess.", "A day off? Bellissimo.",
        "I'll go home, then. Ciao.", "Empty stage. Very zen.", "The premiere is postponed.",
        "My costume, wasted. Wasted!", "Cancelled? My public!", "Ah, the art of doing nothing."
    ]

    static let edited = [
        "A rewrite! Very professional.", "Le mot giusto, finalmente.", "Better diction. Bravo.",
        "The libretto improves.", "A rewrite! Very Puccini.", "Revisions! How literary.",
        "Better. Much better. Bravo.", "Fixing the script? Smart.", "The words sing now.",
        "Edited! Like a true auteur.", "That's clearer. Grazie.", "Ah, the second draft.",
        "Polishing the lines, si?", "Nice phrasing, caro.", "The librettist is busy!",
        "Rewrites before opening night.", "Every word counts. Bene."
    ]
}
