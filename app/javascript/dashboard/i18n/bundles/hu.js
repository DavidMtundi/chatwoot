const files = import.meta.glob('../locale/hu/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
