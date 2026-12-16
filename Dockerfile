# Run the OS Lab Toolkit without installing anything on your computer.
#   docker build -t os-lab-toolkit .
#   docker run -it --rm os-lab-toolkit            # interactive menu
#   docker run -it --rm os-lab-toolkit --test     # self-test
FROM debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends bash gawk procps ncurses-bin \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/os-lab-toolkit
COPY . .
RUN chmod +x main.sh demo.sh tests/run_tests.sh && mkdir -p logs
ENV TERM=xterm-256color
ENTRYPOINT ["./main.sh"]
