---
layout: post
title: "claude costs"
tags: ai
---
well, i had a bit of a sad realization today. i've gotten deep into using LLMs to do code generation at work -- i'm actually not a developer, but once you get used to being able to quickly build software to help you in your day to day work, it starts to become very natural. you need a script that will re-template your powerpoint presentation? sure, have claude build it quick. you need a program that will let you pivot your roadmap by a bunch of different dimensions then output a nice shareable web page? claude can do that. etc. 

every problem starts looking like a nail with this kind of hammer.

since the beginning of march, i've been tracking my token usage while i do all this stuff with claude. initially my goal was to see if i could get away with just paying for the API calls i used in pay-per-token claude code. back in jan and feb, it looked like that might actually be cheaper than the $20/month pro subcription fee. 

but once i started doing "agentic" stuff -- which really means having claude write code for you -- my usage patterns changed drastically. claude limits the number of output tokens you can generate in a 5-hour period to about 44k. this is actually quite small; the assumptions of the claude model are that you're chatting with it as a chatbot. as soon as you start telling it to actually do stuff, it starts eating those output tokens very quickly.

my data for the past 2 months shows that my usage has been steadily climbing. the more i've understood the capabilities of claude and LLM-code-generation generally, the more i've been using it to complete complex tasks. and that means that i can now see how well my usage matches the $20 a month fee.

the short answer -- something like 75% of my sessions would have hit the 5-hour usage cap. so if i want to build software for myself, i'm going to struggle to get it done in a reasonable amount of time. even more distressing, though, was when i looked at the MAX plan, which is 5x the number of output tokens in a 5-hour window. for that plan -- I WAS STILL GOING TO HIT THE CAP about 48% of the time. that's nuts! i went from "maybe i can keep my usage under $20 a month" to "the $100 a month plan would be too small". 

my usage is really spiky, though, so it's possible that i can figure out how to smooth it some. i think the next experiment i need to run is to have claude monitor my token usage and message me when i hit the caps so that i can start to feel just how constraining they are.

this is all a bit depressing, because i was really hoping that i was going to be able to get a personal claude license and really start to build a lot of my own software, and that just looks like it will be either very slow and frustrating, or just not possible without spending a bunch of cash.
