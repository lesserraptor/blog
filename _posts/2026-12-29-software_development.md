---
layout: post
title: "software development post-AI"
tags: ai software
---
just read [this article](https://www.highcaffeinecontent.com/blog/20261224-End-Of-An-Era), and it is both terrifying and exciting in equal measures.

terrifying because look what you can do now. nothing is really safe in software any more. i work on big enterprise projects with tons of integrations, and those integrations are going to continue to be friction on moving quickly. but it's a matter of time now. and the more i can get that software to be thinking in terms of agents driving, the more adaptable we'll be.

exciting because there are no boundaries any more! i've been waiting on a bunch of fixes for feeder.... literally forever. after reading this article, i decided to just try to take matters into my own hands and see what happens. i told my agent how to connect to my phone via ADB, and told it to set itself up for android app dev. after a few minutes, it took a clone of feeder, built a replacement on my computer, and installed it on the phone. i don't even need an emulator on the computer to test with, i can test with the real thing. and ADB gives the agent the ability to "see" what's on the phone, so i can talk to it in terms of what's happening on the phone directly.

the main things i'm thinking about now are going to be maintenance and the consequences of having customized the software. it might not be difficult to take the next feeder release and work it into my "fork" using AI, but if i don't stay on top of it the divergence will get more costly. but if i'm just making it do what i want anyway, do i even need to care about the upstream releases any more? i could just build whatever upstream releases myself if i want it.

i don't love the maintenance this adds for apps that need better security hardening, but for apps for myself that aren't running servers, it might not be too bad.

this is going to be the trick -- where do you want to take on the maintenance of custom code vs leave that for someone else to deal with? i'm betting there are categories of software, but i don't think i know what they are yet.
