const files = import.meta.glob('../locale/th/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
