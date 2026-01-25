---
layout: post
title: "open source music transcription"
tags: music
---
i'll be the first to admit it -- i'm pretty tone deaf. i know there are things i can do to improve my ability to recognize tones, but it's quite overwhelming, and i can't shake the feeling that there's some genetic element to "hearing" tones and recognizing them that i just wasn't dealt.

so, given that, is all hope lost for learning music?

no! computers give you a lot more tools that weren't around when i was a kid learning guitar. we've come a long way from frustrating infinite rewind/play loops. nowadays, you can use youtube to listen to a song, and adjust the play speed. you can also use youtube to watch a live performance and literally watch the person's hands. 

but i want to talk about an even more interesting set of tools today -- track isolation and computerized transcription. to do this, you'll need to use these two services:
- [demucs](https://demucs.danielfrg.com/docs/)
- [basic-pitch](https://github.com/spotify/basic-pitch)

the plan is pretty simple -- grab an mp3 of the song you want to transcribe, and load it into demucs. demucs will split it into 4 tracks: drums, bass, vocals and "other". the "other" track will contain guitar (and any other weirdo instruments). it's not perfect, but this is a good start; especially since listening to the bassline will spell out the chord progression really well.

then, once you've got that split apart, use basic-pitch to transcribe each split track (probably only bass and other, unless you also want the vocal line). basic-pitch will spit out a midi file that you can then convert into guitar tab if you want. 

so it's not perfect; the "other" track might have more than 1 guitar on it, and then the transcription is going to be messy -- but it's going to have the right notes in it, and it'll just be your job to split it apart. you're still going to have to walk through the song slowly and maybe write some stuff down, but it should be much easier to do if you are tone deaf like me. 

i did have claude write me a script to convert midi to tab, i'll try to grab that and add it to this post when i get a min.
